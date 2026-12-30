<#
.SYNOPSIS
    T1·19 · Reads the tenant back and prints PASS / FAIL / WARN / MANUAL per step. Exits 1 if anything FAILs.
.DESCRIPTION
    Works whichever path you took. Read-only.
    The HR check is a fixed rule: everyone HR knows is leaving must be in the last file Purview accepted. It does NOT read InHrFeed
    from config.psd1, so the break-it can't hide from it.
    Insider Risk screens have no documented API, so they print MANUAL with the thing to look at.
    Graph scopes: Application.Read.All, Group.Read.All, User.Read.All, Policy.Read.All, eDiscovery.Read.All
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -Scopes 'Application.Read.All', 'Group.Read.All', 'User.Read.All', 'Policy.Read.All', 'eDiscovery.Read.All'
$pv = Invoke-PurviewPart Read
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result { param([int] $Step, [string] $Check, [ValidateSet('PASS', 'FAIL', 'WARN', 'MANUAL')] [string] $Status, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }
function Test-Rule { param([int] $Step, [string] $Check, $Ok, [string] $Detail = '') Add-Result $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

# ── Step 1 · Roles and audit
Test-Rule 1 'Auditing is on' $pv.AuditOn
foreach ($rg in 'Insider Risk Management', 'eDiscovery Manager') { Test-Rule 1 "You are in: $rg" (@($pv.Roles) -contains $rg) }

# ── Step 2 · HR connector (fixed rule)
$app = Get-OneByName -Path 'applications' -Name $script:AppName
Test-Rule 2 "The connector's app exists" $app
if ($app) { Test-Rule 2 'No secret left on it' (@($app.passwordCredentials | Where-Object { $_ }).Count -eq 0) }
$known = if (Test-Path $script:Roster) { @(Import-Csv $script:Roster) } else { @() }
if (-not $known.Count) { Add-Result 2 'Every leaver HR knows about has reached Purview' FAIL 'no HR list: run plant-before.ps1' }
elseif (-not (Test-Path $script:Receipt)) { Add-Result 2 'Every leaver HR knows about has reached Purview' FAIL "0 of $($known.Count): nothing has been uploaded" }
else {
    $r = Get-Content $script:Receipt -Raw | ConvertFrom-Json
    $sent = @($r.Rows | ForEach-Object { "$($_.UserPrincipalName)|$($_.ResignationDate)" })
    $missing = @($known | Where-Object { $sent -notcontains "$($_.UserPrincipalName)|$($_.ResignationDate)" })
    Test-Rule 2 'Every leaver HR knows about has reached Purview' ($missing.Count -eq 0) "$($known.Count - $missing.Count) of $($known.Count)$(if ($missing) { ', missing: ' + (@($missing.UserPrincipalName | ForEach-Object { $_.Split('@')[0] }) -join ', ') })"
    $when = if ($r.When -is [datetime]) { $r.When.ToUniversalTime() } else { [DateTimeOffset]::Parse($r.When, [Globalization.CultureInfo]::InvariantCulture).UtcDateTime }
    $age = [math]::Round(([DateTime]::UtcNow - $when).TotalDays, 1)
    Test-Rule 2 'The last upload is less than 7 days old' ($age -lt 7) "$age days"
}
Add-Result 2 'RecordsSaved in the connector log matches' MANUAL 'Settings > Data connectors > My connectors > Download log'

# ── Steps 3 and 4 · Insider Risk (portal only)
Add-Result 3 'Names are masked, indicators are on, look-back is 90 days' MANUAL 'Insider Risk Management > Settings'
Add-Result 4 'The policy is healthy and scoped to the leavers group' MANUAL 'Insider Risk Management > Policies'

# ── Step 5 · Adaptive Protection
Test-Rule 5 'DLP policy exists' $pv.DlpMode
if ($pv.DlpMode) {
    if ("$($pv.DlpMode)" -eq 'TestWithoutNotifications') { Add-Result 5 'DLP policy is in simulation' PASS } else { Add-Result 5 'DLP policy is in simulation' WARN "mode: $($pv.DlpMode)" }
    Test-Rule 5 'Its rule blocks outside sharing at Elevated risk' $pv.DlpElevatedBlocks
}
$ca = Get-CaPolicy; $group = Get-OneByName -Path 'groups' -Name $script:GroupName
Test-Rule 5 'Conditional Access policy exists' $ca
if ($ca) {
    Test-Rule 5 'It reads the Elevated insider risk level, and blocks' ("$($ca.conditions.insiderRiskLevels)" -eq 'elevated' -and @($ca.grantControls.builtInControls) -contains 'block')
    Test-Rule 5 'It covers only the leavers group' ($group -and @($ca.conditions.users.includeGroups) -join ',' -eq $group.id -and -not @($ca.conditions.users.includeUsers | Where-Object { $_ -and $_ -ne 'None' }).Count)
    if ($ca.state -eq 'enabledForReportingButNotEnforced') { Add-Result 5 'It is report-only' PASS } else { Add-Result 5 'It is report-only' WARN "state: $($ca.state)" }
}
Add-Result 5 'Adaptive Protection is On' MANUAL 'Insider Risk Management > Adaptive protection > Settings'

# ── Step 6 · Audit retention
Test-Rule 6 'Audit retention policy exists' $pv.KeepFor
if ($pv.KeepFor) {
    $types = @($pv.KeepTypes)
    Test-Rule 6 'It keeps AI chats and laptop events for a year' ("$($pv.KeepFor)" -eq 'TwelveMonths' -and $types -contains 'CopilotInteraction' -and $types -contains 'DLPEndpoint') "$($types -join ', '), $($pv.KeepFor)"
}

# ── Steps 7 to 9
Add-Result 7 'The alert is triaged and shows in Defender XDR' MANUAL 'Insider Risk Management > Alerts, then security.microsoft.com > Alerts'
$case = Get-CaseByName
if (-not $case) { Add-Result 8 'eDiscovery case' WARN 'not open: run open-case.ps1 after you have read the alert' }
else {
    $base = "v1.0/security/cases/ediscoveryCases/$($case.id)"
    $hold = Get-GraphAll -Path "$base/legalHolds" | Where-Object { $_.displayName -eq 'Leaver hold' } | Select-Object -First 1
    Test-Rule 8 'The case has a hold that is on, with no errors' ($hold -and $hold.isEnabled -and "$($hold.status)" -ne 'error' -and -not @($hold.errors | Where-Object { $_ }).Count) "status: $($hold.status)"
    if ($hold) {
        $m = @(Get-GraphAll -Path "$base/legalHolds/$($hold.id)/userSources").Count; $s = @(Get-GraphAll -Path "$base/legalHolds/$($hold.id)/siteSources").Count
        Test-Rule 8 'It covers the mailbox, OneDrive and the site' ($m -eq 1 -and $s -eq 2) "$m mailbox, $s sites"
    }
    Test-Rule 8 'The case has a search' @(Get-GraphAll -Path "$base/searches" | Where-Object { $_.displayName -eq 'Formulas' }).Count
}
Add-Result 9 'Risky AI usage policy exists' MANUAL 'Insider Risk Management > Policies'

$results | Sort-Object Step | Format-Table Step, Status, Check, Detail -AutoSize -Wrap | Out-String -Width 170 | Write-Host
$c = @{}; foreach ($s in 'PASS', 'FAIL', 'WARN', 'MANUAL') { $c[$s] = @($results | Where-Object Status -eq $s).Count }
Write-Host "$($c.PASS) PASS, $($c.FAIL) FAIL, $($c.WARN) WARN, $($c.MANUAL) MANUAL"
if ($c.FAIL) { exit 1 } else { exit 0 }
