<#
.SYNOPSIS
    T1·03 · Reads the tenant and subscription back and prints PASS / FAIL / WARN / MANUAL per step.
    Works whichever path you took: deploy.ps1 or the click-through guide. Exits 1 if anything FAILs.

.DESCRIPTION
    The user consent check is a fixed rule. It does NOT read UserConsentPolicy from config.psd1, so the break-it can't
    hide from it.
    -TrySecret also tries to add a client secret to the lab app, to prove Entra refuses. It needs write scopes. If Entra
    ever allows it, the secret is deleted at once and never shown.
#>
[CmdletBinding()]
param([switch] $TrySecret)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -ReadOnly:(-not $TrySecret)
az account set --subscription $cfg.SubscriptionId | Out-Null
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result { param([int] $Step, [string] $Check, [ValidateSet('PASS', 'FAIL', 'WARN', 'MANUAL')] [string] $Status, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }
function Test-Rule { param([int] $Step, [string] $Check, $Ok, [string] $Detail = '') Add-Result $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

# ── Steps 1 and 2 · The app that got in ──────────────────────────────────────
$graphSp = @(Get-GraphAll -Path "v1.0/servicePrincipals?`$filter=appId eq '$script:GraphAppId'")[0]
$ai = Get-ByName -Type servicePrincipals -DisplayName "$($cfg.Prefix) $script:AiAppName"
if (-not $ai) { Add-Result 2 'Simulated AI Mail Assistant' WARN 'not in the tenant: run plant-before.ps1 to see this step' }
else {
    $left = @(Get-GraphAll -Path "v1.0/servicePrincipals/$($ai.id)/oauth2PermissionGrants")
    Test-Rule 2 'AI Mail Assistant holds no consent' ($left.Count -eq 0) "$($left.Count) left"
    Test-Rule 2 'AI Mail Assistant is switched off' (-not $ai.accountEnabled)
}

# ── Step 3 · User consent (fixed rule) ───────────────────────────────────────
$auth = Invoke-Graph -Method GET -Path 'v1.0/policies/authorizationPolicy'
$self = @(Get-UserConsentPolicies $auth)
$safe = 'ManagePermissionGrantsForSelf.microsoft-user-default-low'
Test-Rule 3 'Users can only consent to low-impact permissions (or not at all)' (@($self | Where-Object { $_ -ne $safe }).Count -eq 0) $(if ($self) { $self -join ', ' } else { 'no user consent' })
Test-Rule 3 'Consent for risky apps stays blocked' (-not $auth.allowUserConsentForRiskyApps)
$low = @(Get-GraphAll -Path "v1.0/servicePrincipals/$($graphSp.id)/delegatedPermissionClassifications" | Where-Object { $_.classification -eq 'low' } | ForEach-Object { $_.permissionName })
$bad = @($low | Where-Object { $_ -match $script:RiskyScope })
Test-Rule 3 'No mail, file or chat permission is classed as low impact' ($bad.Count -eq 0) $(if ($bad) { $bad -join ', ' } else { "low: $($low -join ', ')" })

# ── Step 4 · Admin consent workflow ──────────────────────────────────────────
$req = Invoke-Graph -Method GET -Path 'v1.0/policies/adminConsentRequestPolicy'
Test-Rule 4 'Users can ask an admin to approve an app' $req.isEnabled
Test-Rule 4 'Somebody reviews the requests' (@($req.reviewers).Count -gt 0) "$(@($req.reviewers).Count) reviewer(s)"
if (@($req.reviewers).Count -eq 1) { Add-Result 4 'More than one reviewer' WARN 'one person is a queue, not a workflow' }

# ── Step 5 · Managed identity and storage ────────────────────────────────────
$st = @(Get-AzJson storage account list --resource-group $cfg.ResourceGroup | Where-Object { $_.name -like 'stt103*' })[0]
$id = Get-AzJson identity show --resource-group $cfg.ResourceGroup --name 'id-t103-payroll-sync'
Test-Rule 5 'Managed identity exists' $id
Test-Rule 5 'Storage account keys are switched off' ($st -and $st.allowSharedKeyAccess -eq $false)
if ($id) {
    $ra = @(Get-AzJson role assignment list --assignee $id.principalId --all)
    Test-Rule 5 'The identity has one role: read one container' ($ra.Count -eq 1 -and $ra[0].roleDefinitionName -eq 'Storage Blob Data Reader' -and $ra[0].scope -like '*/containers/payslips') "$($ra.Count) role(s)"
}

# ── Step 6 · The app has no secret ───────────────────────────────────────────
$app = Get-ByName -Type applications -DisplayName "$($cfg.Prefix) $script:SyncAppName"
$sp  = Get-ByName -Type servicePrincipals -DisplayName "$($cfg.Prefix) $script:SyncAppName"
Test-Rule 6 'Payroll sync app exists' ($app -and $sp)
if ($app -and $sp) {
    Test-Rule 6 'It has no client secret' (@($app.passwordCredentials | Where-Object { $_ }).Count -eq 0 -and @($sp.passwordCredentials | Where-Object { $_ }).Count -eq 0)
    $fic = @(Get-GraphAll -Path "v1.0/applications/$($app.id)/federatedIdentityCredentials")
    $good = @($fic | Where-Object { $id -and $_.subject -ceq $id.principalId -and $_.issuer -ceq "https://login.microsoftonline.com/$($cfg.TenantId)/v2.0" -and $_.audiences -ccontains 'api://AzureADTokenExchange' })
    Test-Rule 6 'It trusts the managed identity, and nothing else' ($good.Count -eq 1 -and $fic.Count -eq 1) "$($fic.Count) federated credential(s)"
    $roles = @(Get-GraphAll -Path "v1.0/servicePrincipals/$($sp.id)/appRoleAssignments" | ForEach-Object { $r = $_; if ($r.resourceId -eq $graphSp.id) { ($graphSp.appRoles | Where-Object { $_.id -eq $r.appRoleId }).value } else { 'another API' } })
    Test-Rule 6 'It holds User.Read.All and nothing else' ($roles.Count -eq 1 -and $roles[0] -eq 'User.Read.All') ($roles -join ', ')
    $proof = Join-Path $script:StateDir 'proof.txt'
    if (Test-Path $proof) { Test-Rule 6 'Signed in with no secret (last proof run)' ((Get-Content $proof) -contains 'PROOF OK') }
    else { Add-Result 6 'Sign-in with no secret' MANUAL 'deploy.ps1 runs the proof container' }

    # ── Step 7 · No new secrets ──────────────────────────────────────────────
    $linked = @(Get-GraphAll -Path "v1.0/applications/$($app.id)/appManagementPolicies")
    $block = @($linked | Where-Object { $_.isEnabled -and ($_.restrictions.passwordCredentials | Where-Object { $_.restrictionType -eq 'passwordAddition' -and $_.state -ne 'disabled' }) })
    Test-Rule 7 'A policy blocks new secrets on it' ($block.Count -gt 0)
    if ($TrySecret) {
        $new = $null; $refusal = ''
        try { $new = Invoke-Graph -Method POST -Path "v1.0/applications/$($app.id)/addPassword" -Body @{ passwordCredential = @{ displayName = 'verify: should be refused' } } }
        catch { $refusal = "$_" }
        if ($new) {
            Invoke-Graph -Method POST -Path "v1.0/applications/$($app.id)/removePassword" -Body @{ keyId = $new.keyId } | Out-Null; $new = $null
            Add-Result 7 'Entra refuses a new secret' FAIL 'it was allowed, and deleted at once. A new policy can need a few minutes'
        } elseif ($refusal -match 'policy|CredentialInvalid') { Add-Result 7 'Entra refuses a new secret' PASS 'refused by policy' }
        else { Add-Result 7 'Entra refuses a new secret' WARN 'it failed, but not because of the policy. Run it again' }
    }
}
$def = Invoke-Graph -Method GET -Path 'v1.0/policies/defaultAppManagementPolicy'
$rule = @($def.applicationRestrictions.passwordCredentials | Where-Object { $_.restrictionType -eq 'passwordAddition' })[0]
$mode = if ($def.isEnabled -and $rule) { "$($rule.state)" } else { 'off' }
Add-Result 7 'New secrets are blocked for the whole tenant' $(if ($mode -eq 'enabled') { 'PASS' } else { 'WARN' }) $(if ($mode -eq 'enabled') { 'on' } else { "$($mode): the lab covers one app only. Start in report mode (guide Step 7)" })

# ── Step 8 · Conditional Access for workload identities ──────────────────────
if (-not $cfg.EnableWorkloadIdCa) { Add-Result 8 'Conditional Access for the app' MANUAL 'not built: needs Workload ID Premium' }
else {
    $ca = @(Get-GraphAll -Path 'v1.0/identity/conditionalAccess/policies' | Where-Object { $sp -and $_.conditions.clientApplications.includeServicePrincipals -contains $sp.id })[0]
    Test-Rule 8 'A policy covers the payroll sync app' ($ca -and $ca.state -ne 'disabled') $ca.state
    if ($ca.state -eq 'enabledForReportingButNotEnforced') { Add-Result 8 'Policy is enforced' WARN 'report-only: it blocks nothing yet' }
}
Add-Result 9 'App governance on, with an over-privileged app policy' MANUAL 'guide Step 9 (portal only)'

# ── Report ───────────────────────────────────────────────────────────────────
$colour = @{ PASS = 'Green'; FAIL = 'Red'; WARN = 'Yellow'; MANUAL = 'Cyan' }
foreach ($r in $results) {
    Write-Host ("Step {0,-2} {1,-6} {2}{3}" -f $r.Step, $r.Status, $r.Check, $(if ($r.Detail) { "  ($($r.Detail))" })) -ForegroundColor $colour[$r.Status]
}
$n = @{}; foreach ($k in 'PASS', 'FAIL', 'WARN', 'MANUAL') { $n[$k] = @($results | Where-Object Status -eq $k).Count }
Write-Host ("`n{0} PASS · {1} FAIL · {2} WARN · {3} MANUAL" -f $n.PASS, $n.FAIL, $n.WARN, $n.MANUAL)
if ($n.FAIL -gt 0) { exit 1 }
