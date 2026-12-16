<#
.SYNOPSIS
    T1·01 · Reads the tenant back and prints PASS / FAIL / MANUAL per step. It never changes anything.
    It works whether you built the lab with deploy.ps1 or by following guide/click-through.md, because it looks things
    up by display name.
.EXAMPLE
    .\verify.ps1              # expects report-only CA
    .\verify.ps1 -Enforced    # expects CA turned On
#>
[CmdletBinding()]
param([switch] $Enforced)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -ReadOnly
$results = New-Object System.Collections.Generic.List[object]
function Add-Result([int] $Step, [string] $Check, [string] $Result, [string] $Detail = '') {
    $results.Add([pscustomobject]@{ Step = $Step; Check = $Check; Result = $Result; Detail = $Detail })
}
$expectState = if ($Enforced) { 'enabled' } else { 'enabledForReportingButNotEnforced' }
$p = $cfg.Prefix

# Step 1 · groups and members
$pilot = Get-GroupByName -DisplayName "$p Claims pilot"
$bg    = Get-GroupByName -DisplayName "$p Break-glass (CA exclusion)"
if ($pilot) {
    $n = @((Invoke-Graph -Method GET -Path "v1.0/groups/$($pilot.id)/members?`$select=id").value).Count
    Add-Result 1 'Claims pilot group has members' ($(if ($n -ge 1) { 'PASS' } else { 'FAIL' })) "$n member(s)"
} else { Add-Result 1 'Claims pilot group exists' 'FAIL' 'not found' }
if ($bg) {
    $n = @((Invoke-Graph -Method GET -Path "v1.0/groups/$($bg.id)/members?`$select=id").value).Count
    Add-Result 1 'Break-glass group has members' ($(if ($n -ge 1) { 'PASS' } else { 'FAIL' })) "$n account(s)"
} else { Add-Result 1 'Break-glass group exists' 'FAIL' 'not found' }

$policy = Invoke-Graph -Method GET -Path 'v1.0/policies/authenticationMethodsPolicy'
# Only a tenant still mid-migration needs a warning. The live dev tenant (2026-12-16) returned no value at all, which
# is what a tenant that never had legacy MFA/SSPR method settings looks like.
$mig = $policy.policyMigrationState
if ($mig -in 'preMigration', 'migrationInProgress') {
    Add-Result 0 'Methods policy migration complete' 'WARN' "policyMigrationState = $mig; legacy MFA/SSPR settings may still apply (facts F16)"
}
function Get-Cfg([string] $t) { @($policy.authenticationMethodConfigurations) | Where-Object { $_.'@odata.type' -eq $t } | Select-Object -First 1 }

# Step 2 · passkeys
$fido = Get-Cfg '#microsoft.graph.fido2AuthenticationMethodConfiguration'
$ok = $fido -and $fido.state -eq 'enabled' -and $pilot -and (@($fido.includeTargets).id -contains $pilot.id -or @($fido.includeTargets).id -contains 'all_users')
Add-Result 2 'Passkeys enabled for claims pilot' ($(if ($ok) { 'PASS' } else { 'FAIL' })) "state = $($fido.state)"

# Step 3 · TAP
$tap = Get-Cfg '#microsoft.graph.temporaryAccessPassAuthenticationMethodConfiguration'
$ok = $tap -and $tap.state -eq 'enabled' -and $tap.isUsableOnce -eq $true -and $tap.maximumLifetimeInMinutes -le $cfg.Tap.MaximumLifetimeInMinutes
Add-Result 3 'TAP enabled, one-time, short-lived' ($(if ($ok) { 'PASS' } else { 'FAIL' })) "usableOnce = $($tap.isUsableOnce), max = $($tap.maximumLifetimeInMinutes) min"

# Step 4 · SMS / voice
foreach ($t in '#microsoft.graph.smsAuthenticationMethodConfiguration', '#microsoft.graph.voiceAuthenticationMethodConfiguration') {
    $m = Get-Cfg $t
    if (-not $m) { continue }
    $ok = $m.state -eq 'disabled' -or ($pilot -and @($m.excludeTargets).id -contains $pilot.id)
    Add-Result 4 "$($m.id) not available to claims pilot" ($(if ($ok) { 'PASS' } else { 'FAIL' })) "state = $($m.state)"
}

Add-Result 5 'Custom banned password list' 'MANUAL' 'Portal only: Entra ID > Authentication methods > Password protection (facts F19)'
Add-Result 6 'SSPR uses strong methods only' 'MANUAL' 'Portal only: Entra ID > Password reset (facts F20)'

# Step 7 · Intune compliance
$cpName = "$p Windows compliance (claims)"
$f = [uri]::EscapeDataString("displayName eq '$cpName'")
$cp = @((Invoke-Graph -Method GET -Path "v1.0/deviceManagement/deviceCompliancePolicies?`$filter=$f").value) | Select-Object -First 1
if ($cp) {
    $ok = $cp.bitLockerEnabled -and $cp.secureBootEnabled -and $cp.codeIntegrityEnabled
    Add-Result 7 'Compliance: BitLocker, Secure Boot, code integrity' ($(if ($ok) { 'PASS' } else { 'FAIL' })) "min OS $($cp.osMinimumVersion)"
    $as = @((Invoke-Graph -Method GET -Path "v1.0/deviceManagement/deviceCompliancePolicies/$($cp.id)/assignments").value)
    $ok = $pilot -and (@($as.target.groupId) -contains $pilot.id)
    Add-Result 7 'Compliance assigned to claims pilot' ($(if ($ok) { 'PASS' } else { 'FAIL' })) "$($as.Count) assignment(s)"
} else { Add-Result 7 'Compliance policy exists' 'FAIL' 'not found' }

# Steps 8-13 · Conditional Access
function Test-Ca([int] $Step, [string] $Name, [scriptblock] $Rule, [string] $Api = 'v1.0', [string] $State = $expectState) {
    $pol = Get-CaPolicyByName -DisplayName $Name -Api $Api
    if (-not $pol) { Add-Result $Step $Name 'FAIL' 'policy not found'; return }
    # The exclusion rule from the break-it: break-glass is the ONLY allowed exclusion.
    $ex = @($pol.conditions.users.excludeGroups) + @($pol.conditions.users.excludeUsers) | Where-Object { $_ }
    $bad = @($ex | Where-Object { -not $bg -or $_ -ne $bg.id })
    if ($bad.Count -gt 0) { Add-Result $Step $Name 'FAIL' "non-break-glass exclusion: $($bad -join ', ')"; return }
    if ($pol.state -ne $State) { Add-Result $Step $Name 'FAIL' "state = $($pol.state), expected $State"; return }
    if (-not (& $Rule $pol)) { Add-Result $Step $Name 'FAIL' 'controls or conditions differ from the lab'; return }
    Add-Result $Step $Name 'PASS' "state = $($pol.state)"
}
Test-Ca 8  "$p Block legacy authentication" { param($x) (@($x.grantControls.builtInControls) -contains 'block') -and (@($x.conditions.clientAppTypes) -contains 'other') }
Test-Ca 9  "$p Require phishing-resistant MFA (claims + admins)" { param($x) $x.grantControls.authenticationStrength.id -eq $cfg.PhishingResistantStrengthId }
Test-Ca 10 "$p Require compliant device (claims, Windows)" { param($x) @($x.grantControls.builtInControls) -contains 'compliantDevice' }
Test-Ca 11 "$p Risky sign-in: phishing-resistant MFA" { param($x) (@($x.conditions.signInRiskLevels).Count -ge 1) -and $x.grantControls.authenticationStrength.id -eq $cfg.PhishingResistantStrengthId }
Test-Ca 12 "$p High user risk: secure password change" { param($x) @($x.grantControls.builtInControls) -contains 'passwordChange' }
if ($cfg.StrictCae) {
    # CAE controls can't be report-only (Graph error 1085), so the lab keeps this policy Off until -Enforce.
    $caeState = if ($expectState -eq 'enabled') { 'enabled' } else { 'disabled' }
    $nl = Get-NamedLocationByName -DisplayName "$p Office (trusted egress IPs)"
    if ($nl -and $nl.isTrusted -and @($nl.ipRanges).Count -ge 1) { Add-Result 13 'Trusted office named location' 'PASS' "$(@($nl.ipRanges).Count) range(s)" }
    else { Add-Result 13 'Trusted office named location' 'FAIL' 'missing, not trusted, or no IP ranges' }
    Test-Ca 13 "$p Strict CAE (claims)" { param($x)
        $x.sessionControls.continuousAccessEvaluation.mode -eq 'strictLocation' -and
        (@($x.grantControls.builtInControls) -contains 'block') -and
        (@($x.conditions.locations.includeLocations) -contains 'All') -and $nl -and
        (@($x.conditions.locations.excludeLocations) -contains $nl.id) } -Api 'beta' -State $caeState
}
Add-Result 14 'Help-desk Face Check before resets' 'MANUAL' 'Portal only in this lab: Verified ID > Add-ons (facts F22)'

$results | Sort-Object Step | Format-Table -AutoSize
$fails = @($results | Where-Object Result -eq 'FAIL').Count
if ($fails -gt 0) { Write-Host "$fails check(s) FAILED" -ForegroundColor Red; exit 1 }
Write-Host 'All automated checks PASS. Complete the MANUAL steps from the guide.' -ForegroundColor Green
