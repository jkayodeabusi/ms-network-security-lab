<#
.SYNOPSIS
    T1·03 · Puts the tenant back and removes what the lab made. Asks before it starts.

.DESCRIPTION
      1. Restores the user consent setting, the low-impact list and the admin consent workflow from state/.
         If the old setting was "allow all apps", it says so, because restoring it reopens the door.
      2. Deletes the Conditional Access policy and named location (only if you built Step 8).
      3. Unlinks and deletes the no-secrets policy, then the two lab apps.
      4. Deletes the test users and the resource group.
    App governance is a tenant switch you turned on by hand, so it stays: guide, Teardown.
    Deleted apps and users sit in the Entra recycle bin for 30 days, then go for good.

.EXAMPLE
    .\teardown.ps1 -WhatIf
    .\teardown.ps1
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg
az account set --subscription $cfg.SubscriptionId | Out-Null
if (-not $WhatIfPreference) {
    if (-not $PSCmdlet.ShouldProcess("the T1-03 apps, $($cfg.TestUsers.Count) test users, $($cfg.ResourceGroup); consent settings restored", 'delete')) { return }
    $ConfirmPreference = 'None'   # one clear question, not twenty
}
function Read-Snapshot { param([string] $Name)
    $f = Join-Path $script:StateDir "$Name-before.json"
    if (Test-Path $f) { return Get-Content $f -Raw -Encoding UTF8 | ConvertFrom-Json } }

# 1 · Tenant settings back
$auth = Read-Snapshot 'authorization-policy'
if ($auth) {
    $old = @($auth.defaultUserRolePermissions.permissionGrantPoliciesAssigned)
    if ($old -like '*microsoft-user-default-legacy*') { Write-Warning 'The saved setting is "allow user consent for all apps". Restoring it reopens that door. In a tenant you keep, leave Step 3 in place.' }
    Invoke-Graph -Method PATCH -Path 'v1.0/policies/authorizationPolicy' -What 'user consent setting (restore)' -Body @{
        defaultUserRolePermissions = @{ permissionGrantPoliciesAssigned = $old } } | Out-Null
}
$classFile = Join-Path $script:StateDir 'classifications-before.json'
if (Test-Path $classFile) {
    $before = @(Read-Snapshot 'classifications' | ForEach-Object { $_.permissionName })
    $graphSp = @(Get-GraphAll -Path "v1.0/servicePrincipals?`$filter=appId eq '$script:GraphAppId'")[0]
    $path = "v1.0/servicePrincipals/$($graphSp.id)/delegatedPermissionClassifications"
    foreach ($c in @(Get-GraphAll -Path $path)) {
        if ($c.permissionName -in $cfg.LowImpactScopes -and $c.permissionName -notin $before) {
            Invoke-Graph -Method DELETE -Path "$path/$($c.id)" -What "low-impact mark on $($c.permissionName)" | Out-Null }
    }
}
$req = Read-Snapshot 'admin-consent-request-policy'
if ($req) {
    Invoke-Graph -Method PUT -Path 'v1.0/policies/adminConsentRequestPolicy' -What 'admin consent workflow (restore)' -Body @{
        isEnabled = $req.isEnabled; notifyReviewers = $req.notifyReviewers; remindersEnabled = $req.remindersEnabled
        requestDurationInDays = $req.requestDurationInDays
        reviewers = @($req.reviewers | Where-Object { $_ } | ForEach-Object { @{ query = $_.query; queryType = $_.queryType } }) } | Out-Null
}

# 2 · Conditional Access
if ($cfg.EnableWorkloadIdCa) {
    foreach ($kind in 'policies', 'namedLocations') {
        Get-GraphAll -Path "v1.0/identity/conditionalAccess/$kind" | Where-Object { $_.displayName -like "$($cfg.Prefix) *payroll sync*" } |
            ForEach-Object { Invoke-Graph -Method DELETE -Path "v1.0/identity/conditionalAccess/$kind/$($_.id)" -What $_.displayName | Out-Null }
    }
}

# 3 · Policy and apps. Unlink first: a linked policy can't be deleted.
$pol = @(Get-GraphAll -Path 'v1.0/policies/appManagementPolicies' | Where-Object { $_.displayName -eq $cfg.SecretPolicyName })[0]
foreach ($name in $script:SyncAppName, $script:AiAppName) {
    $app = Get-ByName -Type applications -DisplayName "$($cfg.Prefix) $name"
    if (-not $app) { continue }
    if ($pol -and (@(Get-GraphAll -Path "v1.0/applications/$($app.id)/appManagementPolicies").id -contains $pol.id)) {
        Invoke-Graph -Method DELETE -Path "v1.0/applications/$($app.id)/appManagementPolicies/$($pol.id)/`$ref" -What "no-secrets policy link on '$name'" | Out-Null
    }
    Invoke-Graph -Method DELETE -Path "v1.0/applications/$($app.id)" -What "app '$($app.displayName)'" | Out-Null
}
if ($pol) { Invoke-Graph -Method DELETE -Path "v1.0/policies/appManagementPolicies/$($pol.id)" -What $cfg.SecretPolicyName | Out-Null }

# 4 · Test users and Azure
foreach ($u in $cfg.TestUsers) {
    $x = Get-UserByUpn -Upn "$($u.Alias)@$($cfg.UpnSuffix)"
    if ($x) { Invoke-Graph -Method DELETE -Path "v1.0/users/$($x.id)" -What "test user $($u.Alias)" | Out-Null }
}
if ((az group exists --name $cfg.ResourceGroup) -eq 'true' -and $PSCmdlet.ShouldProcess("resource group $($cfg.ResourceGroup)", 'delete')) {
    az group delete --name $cfg.ResourceGroup --yes --only-show-errors
}
Write-Portal 'app governance stays on until you turn it off (guide, Teardown).'
Write-Host 'Teardown finished. Delete state/ too before you run the lab again: it holds the saved settings.'
