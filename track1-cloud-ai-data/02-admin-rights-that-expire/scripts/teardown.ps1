<#
.SYNOPSIS
    T1·02 · Puts the tenant and subscription back. Never touches the break-glass accounts.

.DESCRIPTION
    Order matters:
      1. Restore the PIM settings for Global Admin, Privileged Role Admin and Owner from the snapshots in state/.
      2. Remove the contractor's Owner eligibility.
      3. Delete the two CA policies, then the two authentication contexts.
         (Unbind the protected actions in the portal FIRST: guide, Teardown.)
      4. Delete the administrative units, the approvers group and the test users (their role assignments go with them).
      5. Remove the lock, the custom role, then the resource group.

.EXAMPLE
    .\teardown.ps1 -WhatIf
    .\teardown.ps1
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -ExtraScopes 'Group.ReadWrite.All'   # deleting the lab group needs write (T1·01 teardown hit 403 without it)
az account set --subscription $cfg.SubscriptionId | Out-Null
$R = $cfg.Roles
$rgScope = "/subscriptions/$($cfg.SubscriptionId)/resourceGroups/$($cfg.ResourceGroup)"
$bgUpns = @($cfg.BreakGlassUpns | ForEach-Object { $_.ToLower() })
$ourRules = 'Expiration_EndUser_Assignment', 'Enablement_EndUser_Assignment', 'AuthenticationContext_EndUser_Assignment',
            'Approval_EndUser_Assignment', 'Expiration_Admin_Eligibility'

# 1 · Entra PIM settings back to the snapshot
foreach ($snap in (Get-ChildItem -Path $script:StateDir -Filter 'pim-entra-before-*.json' -ErrorAction SilentlyContinue)) {
    $p = Get-Content $snap.FullName -Raw | ConvertFrom-Json
    foreach ($rule in @($p.rules | Where-Object { $_.id -in $ourRules })) {
        Invoke-Graph -Method PATCH -Path "v1.0/policies/roleManagementPolicies/$($p.id)/rules/$($rule.id)" -Body $rule `
            -What "restore PIM rule $($rule.id) ($($snap.Name))" | Out-Null
    }
}

# 1b · Owner PIM settings back, 2 · contractor's Owner eligibility removed
$azSnap = Join-Path $script:StateDir 'pim-azure-owner-before.json'
if (Test-Path $azSnap) {
    $p = Get-Content $azSnap -Raw | ConvertFrom-Json
    $rules = @($p.properties.rules | Where-Object { $_.id -in $ourRules })
    Invoke-Arm -Method PATCH -Path $p.id -Body @{ properties = @{ rules = $rules } } -What 'restore Owner PIM settings' | Out-Null
}
$c = Get-UserByUpn -Upn (Get-TestUser $cfg 'contractor')[0]
if ($c) {
    try {
        $el = Invoke-Arm -Method GET -Path "$rgScope/providers/Microsoft.Authorization/roleEligibilitySchedules"
        if (@($el.value) | Where-Object { $_.properties.principalId -eq $c.id -and $_.properties.roleDefinitionId -like "*/$($R.AzureOwner)" }) {
            Invoke-Arm -Method PUT -Path "$rgScope/providers/Microsoft.Authorization/roleEligibilityScheduleRequests/$([guid]::NewGuid())" `
                -What "remove the contractor's Owner eligibility" -Body @{ properties = @{
                    principalId = $c.id; requestType = 'AdminRemove'; justification = 'T1-02 teardown'
                    roleDefinitionId = "/subscriptions/$($cfg.SubscriptionId)/providers/Microsoft.Authorization/roleDefinitions/$($R.AzureOwner)" } } | Out-Null
        }
    } catch { Write-Warning "Owner eligibility: $($_.Exception.Message) (deleting the resource group below removes it anyway)." }
}

# 3 · CA policies, then authentication contexts
foreach ($name in @("$($cfg.Prefix) PIM activation requires phishing-resistant MFA", "$($cfg.Prefix) Protected actions require phishing-resistant MFA")) {
    $pol = Get-CaPolicyByName -DisplayName $name
    if ($pol) { Invoke-Graph -Method DELETE -Path "v1.0/identity/conditionalAccess/policies/$($pol.id)" -What "CA policy '$name'" | Out-Null }
}
foreach ($ctx in @($cfg.EntraPim.AuthContextId, $cfg.ProtectedActionsAuthContextId)) {
    try { Invoke-Graph -Method DELETE -Path "beta/identity/conditionalAccess/authenticationContextClassReferences/$ctx" -What "authentication context $ctx" | Out-Null }
    catch { Write-Warning "Authentication context $ctx not deleted ($($_.Exception.Message)). Unbind protected actions in the portal, then delete it under Conditional Access > Authentication contexts." }
}

# 4 · AUs, approvers group, test users (never break-glass)
foreach ($auName in @($cfg.DublinAuName, $cfg.ExecRmauName)) {
    $f = [uri]::EscapeDataString("displayName eq '$auName'")
    $au = @((Invoke-Graph -Method GET -Path "v1.0/directory/administrativeUnits?`$filter=$f").value) | Select-Object -First 1
    if ($au) { Invoke-Graph -Method DELETE -Path "v1.0/directory/administrativeUnits/$($au.id)" -What "AU '$auName'" | Out-Null }
}
$grp = Get-GroupByName -DisplayName "$($cfg.Prefix) PIM approvers"
if ($grp) { Invoke-Graph -Method DELETE -Path "v1.0/groups/$($grp.id)" -What "group '$($grp.displayName)'" | Out-Null }
foreach ($u in $cfg.TestUsers) {
    $upn = "$($u.Alias)@$($cfg.UpnSuffix)"
    if ($upn.ToLower() -in $bgUpns) { continue }
    $user = Get-UserByUpn -Upn $upn
    if ($user) { Invoke-Graph -Method DELETE -Path "v1.0/users/$($user.id)" -What "test user $upn" | Out-Null }
}

# 5 · Lock, custom role, resource group
if ($PSCmdlet.ShouldProcess("lock, custom role and resource group $($cfg.ResourceGroup)", 'delete')) {
    az lock delete --name 'lock-t102-production' --resource-group $cfg.ResourceGroup --only-show-errors 2>$null
    $roles = @(Invoke-AzList role definition list --custom-role-only true --scope $rgScope | Where-Object { $_.roleName -like "$($cfg.Prefix) App Operator*" } | ForEach-Object { $_.name })
    foreach ($r in @($roles)) {
        if (-not $r) { continue }
        az role assignment delete --role $r --scope $rgScope --only-show-errors 2>$null
        az role definition delete --name $r --scope $rgScope --only-show-errors
    }
    az group delete --name $cfg.ResourceGroup --yes --only-show-errors
}

Remove-Item (Join-Path $script:StateDir 'pim-*-before*.json'), (Join-Path $script:StateDir 'bulk-seeded.txt') -ErrorAction SilentlyContinue -WhatIf:$WhatIfPreference
Write-Host "`nTeardown done. Break-glass accounts were not touched. Remove the Entra diagnostic setting if you added one for this lab (guide, Teardown)." -ForegroundColor Green
