<#
.SYNOPSIS
    T1·02 · Puts the tenant and subscription back. Never touches the break-glass accounts.

.DESCRIPTION
    Order matters:
      1. Restore the PIM settings for Global Admin, Privileged Role Admin and Owner from the snapshots in state/.
      2. Remove the lock (it blocks role changes too), then the contractor's Owner eligibility.
      3. Delete the two CA policies, then the two authentication contexts.
         (Unbind the protected actions in the portal FIRST: guide, Teardown.)
      4. Delete the administrative units, the approvers group and the test users (their role assignments go with them).
      5. Remove the custom role, then the resource group.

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
    # Entra refuses MFA and an authentication context together (MfaAndAcrsConflict, seen live 2026-12-25).
    # So the context goes first when the snapshot has it off, and last when the snapshot has it on.
    $rules = @($p.rules | Where-Object { $_.id -in $ourRules })
    $ctxRule = @($rules | Where-Object { $_.id -eq 'AuthenticationContext_EndUser_Assignment' })
    $others = @($rules | Where-Object { $_.id -ne 'AuthenticationContext_EndUser_Assignment' })
    $ordered = if ($ctxRule -and $ctxRule[0].isEnabled) { $others + $ctxRule } else { $ctxRule + $others }
    foreach ($rule in $ordered) {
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
# The Delete lock also blocks removing a role eligibility under it (ResourceIsLocked, seen live 2026-12-25), so it goes first.
$rgExists = (az group exists --name $cfg.ResourceGroup) -eq 'true'   # false on a second run
if ($rgExists -and $PSCmdlet.ShouldProcess("lock lock-t102-production on $($cfg.ResourceGroup)", 'delete')) {
    az lock delete --name 'lock-t102-production' --resource-group $cfg.ResourceGroup --only-show-errors 2>$null
}
$c = Get-UserByUpn -Upn @(Get-TestUser $cfg 'contractor')[0]
if ($c -and $rgExists) {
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
    # Seen live 2026-12-25: a published context can't be deleted (3003), and a CA policy deleted a moment ago still counts (3001).
    $ctxPath = "beta/identity/conditionalAccess/authenticationContextClassReferences/$ctx"
    $exists = @((Invoke-Graph -Method GET -Path 'beta/identity/conditionalAccess/authenticationContextClassReferences').value | Where-Object { $_.id -eq $ctx })
    if (-not $exists) { continue }
    try {
        Invoke-Graph -Method PATCH -Path $ctxPath -Body @{ isAvailable = $false } -What "unpublish authentication context $ctx" | Out-Null
        for ($try = 1; $try -le 6; $try++) {
            try { Invoke-Graph -Method DELETE -Path $ctxPath -What "authentication context $ctx" | Out-Null; break }
            catch { if ($try -eq 6) { throw }; Start-Sleep -Seconds 10 }
        }
    }
    catch { Write-Warning "Authentication context $ctx not deleted ($($_.Exception.Message)). Unbind protected actions in the portal, then delete it under Conditional Access > Authentication contexts." }
}

# 4 · AUs, approvers group, test users (never break-glass)
foreach ($auName in @($cfg.DublinAuName, $cfg.ExecRmauName)) {
    $f = [uri]::EscapeDataString("displayName eq '$auName'")
    $au = @((Invoke-Graph -Method GET -Path "v1.0/directory/administrativeUnits?`$filter=$f").value) | Select-Object -First 1
    if ($au) { Invoke-Graph -Method DELETE -Path "v1.0/directory/administrativeUnits/$($au.id)" -What "AU '$auName'" | Out-Null }
}
$grp = Get-GroupByName -DisplayName "$($cfg.Prefix) PIM approvers"
if ($grp) {
    try { Invoke-Graph -Method DELETE -Path "v1.0/groups/$($grp.id)" -What "group '$($grp.displayName)'" | Out-Null }
    catch { Write-Warning "Group '$($grp.displayName)' not deleted ($($_.Exception.Message)). Delete it under Entra ID > Groups, or: az ad group delete --group '$($grp.displayName)'" }
}
function Remove-TestUsers {
    # Returns the users Entra still refuses to delete. Right after their roles or restricted AU are removed, Entra goes on
    # protecting them for a few minutes (403, seen live 2026-12-25), so this runs before and after the resource group delete.
    [CmdletBinding(SupportsShouldProcess)] param()
    foreach ($u in $cfg.TestUsers) {
        $upn = "$($u.Alias)@$($cfg.UpnSuffix)"
        if ($upn.ToLower() -in $bgUpns) { continue }
        $user = Get-UserByUpn -Upn $upn
        if (-not $user) { continue }
        $f = [uri]::EscapeDataString("principalId eq '$($user.id)'")
        foreach ($e in @((Invoke-Graph -Method GET -Path "v1.0/roleManagement/directory/roleEligibilitySchedules?`$filter=$f").value)) {
            Invoke-Graph -Method POST -Path 'v1.0/roleManagement/directory/roleEligibilityScheduleRequests' -What "remove eligibility of $upn" -Body @{
                action = 'adminRemove'; justification = 'T1-02 teardown'; roleDefinitionId = $e.roleDefinitionId
                directoryScopeId = $e.directoryScopeId; principalId = $user.id } | Out-Null
        }
        try { Invoke-Graph -Method DELETE -Path "v1.0/users/$($user.id)" -What "test user $upn" | Out-Null } catch { $upn }
    }
}
$left = @(Remove-TestUsers)

# 5 · Custom role, resource group
if ($rgExists -and $PSCmdlet.ShouldProcess("custom role and resource group $($cfg.ResourceGroup)", 'delete')) {
    $roles = @(Invoke-AzList role definition list --custom-role-only true --scope $rgScope | Where-Object { $_.roleName -like "$($cfg.Prefix) App Operator*" } | ForEach-Object { $_.name })
    foreach ($r in @($roles)) {
        if (-not $r) { continue }
        az role assignment delete --role $r --scope $rgScope --only-show-errors 2>$null
        az role definition delete --name $r --scope $rgScope --only-show-errors
    }
    az group delete --name $cfg.ResourceGroup --yes --only-show-errors
}

for ($try = 1; $left.Count -gt 0 -and $try -le 10; $try++) {
    Write-Host "  waiting for Entra to release $($left.Count) test user(s), try $try of 10"
    Start-Sleep -Seconds 30
    $left = @(Remove-TestUsers)
}
if ($left) { Write-Warning "Not deleted yet: $($left -join ', '). Run teardown.ps1 again later, or delete them under Entra ID > Users." }

Remove-Item (Join-Path $script:StateDir 'pim-*-before*.json'), (Join-Path $script:StateDir 'bulk-seeded.txt') -ErrorAction SilentlyContinue -WhatIf:$WhatIfPreference
Write-Host "`nTeardown done. Break-glass accounts were not touched. Remove the Entra diagnostic setting if you added one for this lab (guide, Teardown)." -ForegroundColor Green
