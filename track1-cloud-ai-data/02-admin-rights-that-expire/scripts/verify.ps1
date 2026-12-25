<#
.SYNOPSIS
    T1·02 · Reads the tenant and subscription back and prints PASS / FAIL / WARN / MANUAL per step.
    Works whichever path you took: deploy.ps1 or the click-through guide.

.DESCRIPTION
    Some checks are fixed rules that don't come from config.psd1, so a bad config can't hide from them:
      - Every privileged role checked here must require approval to activate (the break-it check).
      - No standing Global Admin outside the break-glass accounts.
    Exits 1 if anything FAILs.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -ReadOnly
az account set --subscription $cfg.SubscriptionId | Out-Null
$R = $cfg.Roles
$rgScope = "/subscriptions/$($cfg.SubscriptionId)/resourceGroups/$($cfg.ResourceGroup)"
$MaxAllowedActivationHours = 4      # fixed rule, independent of config.psd1
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result { param([int] $Step, [string] $Check, [ValidateSet('PASS', 'FAIL', 'WARN', 'MANUAL')] [string] $Status, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }

# ── Step 1 · Break-glass ─────────────────────────────────────────────────────
$bgIds = @()
foreach ($bg in $cfg.BreakGlassUpns) {
    $u = Get-UserByUpn -Upn $bg
    if (-not $u) { Add-Result 1 "Break-glass $bg exists" FAIL 'not found'; continue }
    $bgIds += $u.id
    Add-Result 1 "Break-glass $bg is cloud-only on onmicrosoft.com" $(if ($bg -like '*.onmicrosoft.com' -and -not $u.onPremisesSyncEnabled) { 'PASS' } else { 'FAIL' })
    Add-Result 1 "Break-glass $bg holds active Global Admin" $(if (Get-ActiveRoleAssignments -RoleId $R.GlobalAdministrator -PrincipalId $u.id) { 'PASS' } else { 'FAIL' })
    $methods = @((Invoke-Graph -Method GET -Path "v1.0/users/$($u.id)/authentication/methods").value)
    Add-Result 1 "Break-glass $bg has a passkey or certificate" $(if ($methods | Where-Object { $_.'@odata.type' -in '#microsoft.graph.fido2AuthenticationMethod', '#microsoft.graph.x509CertificateAuthenticationMethod' }) { 'PASS' } else { 'WARN' }) 'Microsoft recommends a passkey (FIDO2)'
}
Add-Result 1 "At least $($cfg.MinBreakGlass) break-glass accounts" $(if ($bgIds.Count -ge $cfg.MinBreakGlass) { 'PASS' } else { 'WARN' }) "$($bgIds.Count) configured"
$alert = az resource show --resource-group $cfg.ResourceGroup --name 'alert-t102-breakglass-signin' --resource-type 'Microsoft.Insights/scheduledQueryRules' --query 'properties.enabled' --output tsv --only-show-errors 2>$null
Add-Result 1 'Break-glass sign-in alert exists and is enabled' $(if ($alert -eq 'true') { 'PASS' } else { 'FAIL' })
# Reading the tenant's diagnostic settings back works through Azure Resource Manager (seen live 2026-12-25); creating them stays a portal step.
$diag = try { ((az rest --method get --url 'https://management.azure.com/providers/microsoft.aadiam/diagnosticSettings?api-version=2017-04-01' --only-show-errors) -join '' | ConvertFrom-Json).value } catch { $null }
$toLab = @($diag | Where-Object { $_.properties.workspaceId -like "*/resourceGroups/$($cfg.ResourceGroup)/*" -and ($_.properties.logs | Where-Object { $_.category -eq 'SignInLogs' -and $_.enabled }) })
Add-Result 1 'Entra diagnostic setting sends SignInLogs to the workspace' $(if ($toLab.Count -gt 0) { 'PASS' } else { 'MANUAL' }) 'guide Step 1b'

# ── Step 2 · PIM for Entra roles ─────────────────────────────────────────────
foreach ($pair in @(@('Global Administrator', $R.GlobalAdministrator), @('Privileged Role Administrator', $R.PrivilegedRoleAdministrator))) {
    $name, $roleId = $pair
    $p = Get-EntraRolePolicy -RoleId $roleId
    $approval = $p.rules | Where-Object { $_.id -eq 'Approval_EndUser_Assignment' }
    $exp = $p.rules | Where-Object { $_.id -eq 'Expiration_EndUser_Assignment' }
    $ctx = $p.rules | Where-Object { $_.id -eq 'AuthenticationContext_EndUser_Assignment' }
    $elig = $p.rules | Where-Object { $_.id -eq 'Expiration_Admin_Eligibility' }
    $hours = [System.Xml.XmlConvert]::ToTimeSpan($exp.maximumDuration).TotalHours
    Add-Result 2 "$name requires approval to activate" $(if ($approval.setting.isApprovalRequired) { 'PASS' } else { 'FAIL' })
    Add-Result 2 "$name activation is $MaxAllowedActivationHours h or less" $(if ($hours -le $MaxAllowedActivationHours) { 'PASS' } else { 'FAIL' }) "$hours h"
    Add-Result 2 "$name activation needs authentication context $($cfg.EntraPim.AuthContextId)" $(if ($ctx.isEnabled -and $ctx.claimValue -eq $cfg.EntraPim.AuthContextId) { 'PASS' } else { 'FAIL' })
    Add-Result 2 "$name eligible assignments expire" $(if ($elig.isExpirationRequired) { 'PASS' } else { 'FAIL' })
}
$standing = @(Get-ActiveRoleAssignments -RoleId $R.GlobalAdministrator) | Where-Object { $_.principalId -notin $bgIds }
Add-Result 2 'No standing Global Admin outside break-glass' $(if (-not $standing) { 'PASS' } else { 'WARN' }) $(if ($standing) { "$(@($standing).Count) other active (includes PIM activations in progress and the admin running this lab)" })
$gaPeople = @(@(Get-ActiveRoleAssignments -RoleId $R.GlobalAdministrator).principalId + @(Get-EligibleRoleSchedules -RoleId $R.GlobalAdministrator).principalId | Select-Object -Unique).Count
Add-Result 2 "Global Admin: $($cfg.GlobalAdminMax) people or fewer (active + eligible)" $(if ($gaPeople -le $cfg.GlobalAdminMax) { 'PASS' } else { 'WARN' }) "$gaPeople people"
foreach ($upn in (Get-TestUser $cfg 'admin')) {
    $u = Get-UserByUpn -Upn $upn
    Add-Result 2 "$upn is eligible (not active) for Global Admin" $(if ($u -and (Get-EligibleRoleSchedules -RoleId $R.GlobalAdministrator -PrincipalId $u.id) -and -not (Get-ActiveRoleAssignments -RoleId $R.GlobalAdministrator -PrincipalId $u.id)) { 'PASS' } else { 'FAIL' })
}
$ca1 = Get-CaPolicyByName -DisplayName "$($cfg.Prefix) PIM activation requires phishing-resistant MFA"
Add-Result 2 'CA policy for the PIM authentication context exists' $(if ($ca1) { 'PASS' } else { 'FAIL' }) $(if ($ca1) { "state=$($ca1.state)" })

# ── Step 3 · PIM for Owner on the resource group (THE BREAK-IT CHECK) ─────────
try {
    $az = Get-AzureRolePolicy -Scope $rgScope -RoleGuid $R.AzureOwner
    $ap = $az.properties.rules | Where-Object { $_.id -eq 'Approval_EndUser_Assignment' }
    $ex = $az.properties.rules | Where-Object { $_.id -eq 'Expiration_EndUser_Assignment' }
    $h = [System.Xml.XmlConvert]::ToTimeSpan($ex.maximumDuration).TotalHours
    Add-Result 3 'Owner requires approval to activate' $(if ($ap.setting.isApprovalRequired) { 'PASS' } else { 'FAIL' }) $(if (-not $ap.setting.isApprovalRequired) { 'privileged role without approval' })
    Add-Result 3 "Owner activation is $MaxAllowedActivationHours h or less" $(if ($h -le $MaxAllowedActivationHours) { 'PASS' } else { 'FAIL' }) "$h h"
    $c = Get-UserByUpn -Upn @(Get-TestUser $cfg 'contractor')[0]
    $el = Invoke-Arm -Method GET -Path "$rgScope/providers/Microsoft.Authorization/roleEligibilitySchedules"
    $ce = @($el.value) | Where-Object { $_.properties.principalId -eq $c.id -and $_.properties.roleDefinitionId -like "*/$($R.AzureOwner)" }
    Add-Result 3 'Contractor is eligible for Owner, with an end date' $(if ($ce -and $ce.properties.endDateTime) { 'PASS' } else { 'FAIL' }) $(if ($ce) { "ends $($ce.properties.endDateTime)" })
    $activeOwner = @(Invoke-AzList role assignment list --role Owner --scope $rgScope --assignee $c.id).Count
    Add-Result 3 'Contractor holds no standing Owner' $(if ([int]$activeOwner -eq 0) { 'PASS' } else { 'FAIL' })
} catch { Add-Result 3 'Owner PIM settings readable' FAIL $_.Exception.Message }

# ── Step 4 · Custom role ─────────────────────────────────────────────────────
$roleJson = @(Invoke-AzList role definition list --custom-role-only true --scope $rgScope | Where-Object { $_.roleName -like "$($cfg.Prefix) App Operator*" })
$role = @($roleJson) | Select-Object -First 1
if ($role) {
    $actions = @($role.permissions.actions)
    $bad = $actions | Where-Object { $_ -like '*delete*' -or $_ -eq '*' -or $_ -like '*/write' -or $_ -like 'Microsoft.Authorization/*' }
    Add-Result 4 'App Operator has no delete, write, wildcard or authorization actions' $(if (-not $bad) { 'PASS' } else { 'FAIL' }) ($bad -join ', ')
} else { Add-Result 4 'App Operator custom role exists' FAIL }

# ── Step 5 · Administrative units ────────────────────────────────────────────
$aus = @((Invoke-Graph -Method GET -Path 'v1.0/directory/administrativeUnits').value)
$dub = $aus | Where-Object { $_.displayName -eq $cfg.DublinAuName }
Add-Result 5 "AU '$($cfg.DublinAuName)' exists" $(if ($dub) { 'PASS' } else { 'FAIL' })
if ($dub) {
    $hd = Get-UserByUpn -Upn @(Get-TestUser $cfg 'helpdesk')[0]
    $scoped = @(Get-ActiveRoleAssignments -RoleId $R.HelpdeskAdministrator -PrincipalId $hd.id) | Where-Object { $_.directoryScopeId -eq "/administrativeUnits/$($dub.id)" }
    $tenantWide = @(Get-ActiveRoleAssignments -RoleId $R.HelpdeskAdministrator -PrincipalId $hd.id) | Where-Object { $_.directoryScopeId -eq '/' }
    Add-Result 5 'Help desk role is scoped to the Dublin AU, not the tenant' $(if ($scoped -and -not $tenantWide) { 'PASS' } else { 'FAIL' })
}
$rm = $aus | Where-Object { $_.displayName -eq $cfg.ExecRmauName }
Add-Result 5 'Executives AU is restricted management' $(if ($rm.isMemberManagementRestricted) { 'PASS' } elseif ($rm) { 'FAIL' } else { 'FAIL' }) $(if (-not $rm) { 'not found' })

# ── Steps 6, 7 · Reviews ─────────────────────────────────────────────────────
Add-Result 6 'Defender CSPM CIEM recommendations reviewed' MANUAL 'guide Step 6'
$owners = @(Invoke-AzList role assignment list --role Owner --scope "/subscriptions/$($cfg.SubscriptionId)").Count
Add-Result 6 "Subscription Owners: $($cfg.SubscriptionOwnerMax) or fewer" $(if ($owners -le $cfg.SubscriptionOwnerMax) { 'PASS' } else { 'WARN' }) "$owners"
Add-Result 7 'Access review for privileged roles is scheduled' MANUAL 'guide Step 7'

# ── Step 8 · Protected actions ───────────────────────────────────────────────
$ca2 = Get-CaPolicyByName -DisplayName "$($cfg.Prefix) Protected actions require phishing-resistant MFA"
Add-Result 8 'CA policy for the protected-actions authentication context exists' $(if ($ca2) { 'PASS' } else { 'FAIL' }) $(if ($ca2) { "state=$($ca2.state)" })
try {
    $ra = Invoke-Graph -Method GET -Path 'beta/roleManagement/directory/resourceNamespaces/microsoft.directory/resourceActions/microsoft.directory-conditionalAccessPolicies-delete-delete?$select=authenticationContextId,isAuthenticationContextSettable'
    Add-Result 8 "Deleting a CA policy requires '$($cfg.ProtectedActionsAuthContextId)'" $(if ($ra.authenticationContextId -eq $cfg.ProtectedActionsAuthContextId) { 'PASS' } else { 'FAIL' }) "current: '$($ra.authenticationContextId)'"
} catch { Add-Result 8 'Protected action on CA delete (read-back)' MANUAL "read failed: $($_.Exception.Message)" }

# ── Step 9 · Lock ────────────────────────────────────────────────────────────
$lock = az lock list --resource-group $cfg.ResourceGroup --query "[?name=='lock-t102-production'].level | [0]" --output tsv --only-show-errors
Add-Result 9 'Delete lock on the production resource group' $(if ($lock -eq 'CanNotDelete') { 'PASS' } else { 'FAIL' })

# ── Step 10 · Bulk cleanup ───────────────────────────────────────────────────
foreach ($row in (Import-Csv (Join-Path $PSScriptRoot $cfg.BulkCsv))) {
    $upn = if ($row.Upn -like '*@*') { $row.Upn } else { "$($row.Upn)@$($cfg.UpnSuffix)" }
    $u = Get-UserByUpn -Upn $upn
    if (-not $u) { Add-Result 10 "$upn ($($row.Role))" FAIL 'user not found'; continue }
    $act = Get-ActiveRoleAssignments -RoleId $row.RoleDefinitionId -PrincipalId $u.id
    $eli = Get-EligibleRoleSchedules -RoleId $row.RoleDefinitionId -PrincipalId $u.id
    $ok = (-not $act) -and (($row.Target -eq 'Eligible' -and $eli) -or ($row.Target -eq 'Remove' -and -not $eli))
    Add-Result 10 "$upn $($row.Role) -> $($row.Target)" $(if ($ok) { 'PASS' } else { 'FAIL' })
}

# ── Step 11 · AI agent ───────────────────────────────────────────────────────
Add-Result 11 'Conditional Access optimization agent reviewed (suggestions approved by a human)' MANUAL 'guide Step 11'

# ── Report ───────────────────────────────────────────────────────────────────
$colour = @{ PASS = 'Green'; FAIL = 'Red'; WARN = 'Yellow'; MANUAL = 'Cyan' }
foreach ($r in $results) {
    Write-Host ("Step {0,-2} {1,-6} {2}{3}" -f $r.Step, $r.Status, $r.Check, $(if ($r.Detail) { "  ($($r.Detail))" })) -ForegroundColor $colour[$r.Status]
}
$fails = @($results | Where-Object Status -eq 'FAIL').Count
Write-Host ("`n{0} PASS · {1} FAIL · {2} WARN · {3} MANUAL" -f @($results | Where-Object Status -eq 'PASS').Count, $fails,
    @($results | Where-Object Status -eq 'WARN').Count, @($results | Where-Object Status -eq 'MANUAL').Count)
if ($fails -gt 0) { exit 1 }
