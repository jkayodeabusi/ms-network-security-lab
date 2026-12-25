<#
.SYNOPSIS
    T1·02 · Just-in-Time Admin Access with Microsoft Entra Privileged Identity Management. Builds the same end state as guide/click-through.md, step for step.

.DESCRIPTION
    Safe by default:
      - Every change supports -WhatIf.
      - The two Conditional Access policies (PIM activation, protected actions) are created in REPORT-ONLY.
        -Enforce turns them on, but only after checking that YOU have a phishing-resistant method registered.
      - The script refuses to run unless at least one break-glass account in config.psd1 is an ACTIVE Global Admin.
      - The PIM settings it changes are saved first to state/, so teardown.ps1 can put them back.

    TENANT-WIDE WARNING: PIM role settings for Global Administrator and Privileged Role Administrator apply to the
    whole tenant. After Step 2, activating those roles needs approval from the 'T1-02 PIM approvers' group.
    RUN IN A DEV OR TRIAL TENANT ONLY.

    Needs: Entra ID P2 or Entra ID Governance (PIM), Entra ID P1 (AUs, protected actions), Azure CLI with Bicep,
    Microsoft.Graph.Authentication. Run as Global Administrator of the DEV tenant, and Owner of the TEST subscription.

.EXAMPLE
    .\deploy.ps1 -WhatIf     # preview every change
    .\deploy.ps1             # deploy; CA policies in report-only
    .\deploy.ps1 -Enforce    # also switch the two CA policies on
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Enforce)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg
Assert-TenantPlans -Plans @{ AAD_PREMIUM_P2 = 'Entra ID P2: PIM, Steps 2-3'; AAD_PREMIUM = 'Entra ID P1: administrative units, protected actions' }
az account set --subscription $cfg.SubscriptionId | Out-Null
$caState = if ($Enforce) { 'enabled' } else { 'enabledForReportingButNotEnforced' }
$rgScope = "/subscriptions/$($cfg.SubscriptionId)/resourceGroups/$($cfg.ResourceGroup)"
$R = $cfg.Roles

# ── Safety gate: a way back in must exist before any right is taken away ─────
$bgIds = Get-BreakGlassIds -Config $cfg
$bgActiveGa = @($bgIds | Where-Object { Get-ActiveRoleAssignments -RoleId $R.GlobalAdministrator -PrincipalId $_ })
if ($bgActiveGa.Count -lt 1) {
    throw 'No break-glass account in config.psd1 holds an ACTIVE Global Administrator assignment. Fix that first (guide Step 1).'
}
if ($bgActiveGa.Count -lt $cfg.MinBreakGlass) {
    Write-Warning "Only $($bgActiveGa.Count) break-glass account(s) hold active Global Admin. Microsoft recommends at least $($cfg.MinBreakGlass)."
}
if ($Enforce) {
    $mine = Invoke-Graph -Method GET -Path 'v1.0/me/authentication/methods'
    $strong = @($mine.value) | Where-Object { $_.'@odata.type' -in '#microsoft.graph.fido2AuthenticationMethod',
        '#microsoft.graph.windowsHelloForBusinessAuthenticationMethod', '#microsoft.graph.x509CertificateAuthenticationMethod' }
    if (-not $strong) { throw 'You have no phishing-resistant method registered. Register a passkey first, then run -Enforce again.' }
}

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 1 'Test users, break-glass check, and the Bicep deployment (approvers, alert, custom role, lock)'
# Users can't be created in Graph Bicep, so they're created here with random, thrown-away passwords.
foreach ($u in $cfg.TestUsers) {
    $upn = "$($u.Alias)@$($cfg.UpnSuffix)"
    if (-not (Get-UserByUpn -Upn $upn)) {
        $pw = -join ((48..57) + (65..90) + (97..122) + (33, 35, 36, 37, 42) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
        Invoke-Graph -Method POST -Path 'v1.0/users' -What "user $upn" -Body @{
            accountEnabled = $true; displayName = $u.DisplayName; mailNickname = $u.Alias; userPrincipalName = $upn
            usageLocation = $cfg.UsageLocation; passwordProfile = @{ forceChangePasswordNextSignIn = $true; password = $pw }
        } | Out-Null
        $pw = $null
    }
}
$contractor = if ($WhatIfPreference) { $null } else { Get-UserByUpn -Upn @(Get-TestUser $cfg 'contractor')[0] }

$bicepDir   = Join-Path $script:LabRoot 'bicep'
$paramsFile = Join-Path $script:StateDir 'bicep.parameters.json'
@{
    '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'
    contentVersion = '1.0.0.0'
    parameters = @{
        prefix              = @{ value = $cfg.Prefix }
        approverUpns        = @{ value = @(Get-TestUser $cfg 'approver') }
        breakGlassObjectIds = @{ value = @($bgIds) }
        contractorObjectId  = @{ value = $(if ($contractor) { $contractor.id } else { '00000000-0000-0000-0000-000000000000' }) }
        alertEmail          = @{ value = $cfg.AlertEmail }
    }
} | ConvertTo-Json -Depth 10 | Set-Content -Path $paramsFile -Encoding UTF8 -WhatIf:$false

if ($PSCmdlet.ShouldProcess("resource group $($cfg.ResourceGroup): approvers group, alert, custom role, lock", 'deploy')) {
    az group create --name $cfg.ResourceGroup --location $cfg.Location --only-show-errors | Out-Null
    # Graph Bicep creates a group, then reads it straight back. Entra replicates new objects with a short delay, so
    # that read can return NotFound on a first run (seen live 2026-12-16). The template is create-or-update, so a
    # retry is safe: it finds the group and finishes the members.
    for ($try = 1; $try -le 3; $try++) {
        $out = az deployment group create --resource-group $cfg.ResourceGroup --name 't102-main' `
            --template-file (Join-Path $bicepDir 'main.bicep') --parameters "@$paramsFile" `
            --query 'properties.outputs' --output json --only-show-errors | ConvertFrom-Json
        if ($LASTEXITCODE -eq 0 -and $out) { break }
        if ($try -lt 3) { Write-Warning "Deployment attempt $try failed. NotFound above = Entra replication, a retry helps. OverQuota = change Location in config.psd1. Retrying in 30 s..."; Start-Sleep -Seconds 30 }
    }
    if ($LASTEXITCODE -ne 0 -or -not $out) { throw 'Bicep deployment failed. See the az output above.' }
    $out | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $script:StateDir 'outputs.json') -Encoding UTF8
    $approversId = $out.approversGroupId.value
} else {
    Write-Host '  (WhatIf) Bicep what-if needs real user IDs, so it runs only after the users exist. Run without -WhatIf once.'
    $approversId = '00000000-0000-0000-0000-000000000000'
}
Write-Portal 'Step 1b · Entra ID > Monitoring > Diagnostic settings: send SignInLogs to the law-t102-* workspace (no documented template; facts.md L1). The alert needs it.'

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 2 'PIM for Entra roles: approval, 2-hour activation, authentication context, expiring eligibility'
Set-AuthContext -Id $cfg.EntraPim.AuthContextId -DisplayName "$($cfg.Prefix) PIM activation" `
    -Description 'Required to activate Global Administrator or Privileged Role Administrator (T1-02 lab).'
Set-CaPolicy -Policy @{
    displayName   = "$($cfg.Prefix) PIM activation requires phishing-resistant MFA"
    state         = $caState
    conditions    = @{
        users        = @{ includeUsers = @('All'); excludeUsers = @($bgIds) }
        applications = @{ includeAuthenticationContextClassReferences = @($cfg.EntraPim.AuthContextId) }
        clientAppTypes = @('all')
    }
    grantControls = @{ operator = 'OR'; authenticationStrength = @{ id = $cfg.PhishingResistantStrengthId } }
}

$h = $cfg.EntraPim.MaxActivationHours
foreach ($roleId in @($R.GlobalAdministrator, $R.PrivilegedRoleAdministrator)) {
    $policy = Get-EntraRolePolicy -RoleId $roleId
    $snap = Join-Path $script:StateDir "pim-entra-before-$roleId.json"
    if (-not (Test-Path $snap)) { $policy | ConvertTo-Json -Depth 20 | Set-Content $snap -Encoding UTF8 }   # first run only
    $base = "v1.0/policies/roleManagementPolicies/$($policy.id)/rules"
    $rules = @(
        @{ '@odata.type' = '#microsoft.graph.unifiedRoleManagementPolicyExpirationRule'; id = 'Expiration_EndUser_Assignment'
           isExpirationRequired = $true; maximumDuration = "PT${h}H"; target = (New-RuleTarget EndUser Assignment) }
        @{ '@odata.type' = '#microsoft.graph.unifiedRoleManagementPolicyEnablementRule'; id = 'Enablement_EndUser_Assignment'
           enabledRules = @('Justification'); target = (New-RuleTarget EndUser Assignment) }   # MFA comes from the auth context
        @{ '@odata.type' = '#microsoft.graph.unifiedRoleManagementPolicyAuthenticationContextRule'; id = 'AuthenticationContext_EndUser_Assignment'
           isEnabled = $true; claimValue = $cfg.EntraPim.AuthContextId; target = (New-RuleTarget EndUser Assignment) }
        @{ '@odata.type' = '#microsoft.graph.unifiedRoleManagementPolicyApprovalRule'; id = 'Approval_EndUser_Assignment'
           target = (New-RuleTarget EndUser Assignment)
           setting = @{ '@odata.type' = 'microsoft.graph.approvalSettings'; isApprovalRequired = [bool]$cfg.EntraPim.RequireApproval
                        isApprovalRequiredForExtension = $false; isRequestorJustificationRequired = $true; approvalMode = 'SingleStage'
                        approvalStages = @(@{ approvalStageTimeOutInDays = 1; isApproverJustificationRequired = $true
                            escalationTimeInMinutes = 0; isEscalationEnabled = $false; escalationApprovers = @()
                            primaryApprovers = @(@{ '@odata.type' = '#microsoft.graph.groupMembers'; groupId = $approversId }) }) } }
        @{ '@odata.type' = '#microsoft.graph.unifiedRoleManagementPolicyExpirationRule'; id = 'Expiration_Admin_Eligibility'
           isExpirationRequired = $true; maximumDuration = "P$($cfg.EntraPim.EligibleExpiryDays)D"; target = (New-RuleTarget Admin Eligibility) }
    )
    foreach ($rule in $rules) {
        Invoke-Graph -Method PATCH -Path "$base/$($rule.id)" -Body $rule -What "PIM rule $($rule.id) on role $roleId" | Out-Null
    }
}
# Eligible (not active) Global Admin for the two admin test users, expiring.
foreach ($upn in (Get-TestUser $cfg 'admin')) {
    $u = Get-UserByUpn -Upn $upn
    if (-not $u) { continue }   # -WhatIf before the users exist
    if (Get-EligibleRoleSchedules -RoleId $R.GlobalAdministrator -PrincipalId $u.id) { continue }
    Invoke-Graph -Method POST -Path 'v1.0/roleManagement/directory/roleEligibilityScheduleRequests' -What "eligible Global Admin for $upn" -Body @{
        action = 'adminAssign'; justification = 'T1-02: eligible, not standing'; roleDefinitionId = $R.GlobalAdministrator
        directoryScopeId = '/'; principalId = $u.id
        scheduleInfo = @{ startDateTime = (Get-Date).ToUniversalTime().ToString('o')
                          expiration = @{ type = 'afterDateTime'; endDateTime = (Get-Date).AddDays($cfg.EntraPim.EligibleExpiryDays - 1).ToUniversalTime().ToString('o') } }
    } | Out-Null
}
Write-Warning ($(if ($WhatIfPreference) { '(WhatIf) After a real run: ' } else { '' }) + 'From now on, activating Global Admin or Privileged Role Admin through PIM needs approval from the T1-02 approvers. Your break-glass accounts are unaffected (active, permanent).')

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 3 'PIM for Azure roles: Owner on the production resource group (Azure Resource Manager API)'
if ($WhatIfPreference) {
    Write-Host "  (WhatIf) would update the Owner PIM policy at $rgScope and make the contractor eligible until $($cfg.OwnerPim.ContractEndDate)."
} else {
    $azPolicy = Get-AzureRolePolicy -Scope $rgScope -RoleGuid $R.AzureOwner
    $snap = Join-Path $script:StateDir 'pim-azure-owner-before.json'
    if (-not (Test-Path $snap)) { $azPolicy | ConvertTo-Json -Depth 20 | Set-Content $snap -Encoding UTF8 }
    $t = { param($caller, $level) @{ caller = $caller; operations = @('All'); level = $level; targetObjects = $null; inheritableSettings = $null; enforcedSettings = $null } }
    $azRules = @(
        @{ id = 'Expiration_EndUser_Assignment'; ruleType = 'RoleManagementPolicyExpirationRule'
           isExpirationRequired = $true; maximumDuration = "PT$($cfg.OwnerPim.MaxActivationHours)H"; target = (& $t 'EndUser' 'Assignment') }
        @{ id = 'Enablement_EndUser_Assignment'; ruleType = 'RoleManagementPolicyEnablementRule'
           enabledRules = @('MultiFactorAuthentication', 'Justification'); target = (& $t 'EndUser' 'Assignment') }
        @{ id = 'Approval_EndUser_Assignment'; ruleType = 'RoleManagementPolicyApprovalRule'; target = (& $t 'EndUser' 'Assignment')
           setting = @{ isApprovalRequired = [bool]$cfg.OwnerPim.RequireApproval; isApprovalRequiredForExtension = $false
                        isRequestorJustificationRequired = $true; approvalMode = 'SingleStage'
                        approvalStages = @(@{ approvalStageTimeOutInDays = 1; isApproverJustificationRequired = $true; escalationTimeInMinutes = 0
                            isEscalationEnabled = $false; escalationApprovers = $null
                            primaryApprovers = @(@{ id = $approversId; description = "$($cfg.Prefix) PIM approvers"; isBackup = $false; userType = 'Group' }) }) } }
        @{ id = 'Expiration_Admin_Eligibility'; ruleType = 'RoleManagementPolicyExpirationRule'
           isExpirationRequired = $true; maximumDuration = 'P365D'; target = (& $t 'Admin' 'Eligibility') }
    )
    Invoke-Arm -Method PATCH -Path ($azPolicy.id) -Body @{ properties = @{ rules = $azRules } } -What 'Owner PIM settings on the resource group' | Out-Null

    $schedules = Invoke-Arm -Method GET -Path "$rgScope/providers/Microsoft.Authorization/roleEligibilitySchedules"
    $has = @($schedules.value) | Where-Object { $_.properties.principalId -eq $contractor.id -and $_.properties.roleDefinitionId -like "*/$($R.AzureOwner)" }
    if (-not $has) {
        $end = ([datetime]$cfg.OwnerPim.ContractEndDate).ToUniversalTime().ToString('o')
        Invoke-Arm -Method PUT -Path "$rgScope/providers/Microsoft.Authorization/roleEligibilityScheduleRequests/$([guid]::NewGuid())" `
            -What "eligible Owner for the contractor until $($cfg.OwnerPim.ContractEndDate)" -Body @{ properties = @{
                principalId = $contractor.id; requestType = 'AdminAssign'; justification = 'T1-02: eligible Owner, ends with the contract'
                roleDefinitionId = "/subscriptions/$($cfg.SubscriptionId)/providers/Microsoft.Authorization/roleDefinitions/$($R.AzureOwner)"
                scheduleInfo = @{ startDateTime = (Get-Date).ToUniversalTime().ToString('o'); expiration = @{ type = 'AfterDateTime'; endDateTime = $end } } } } | Out-Null
    }
}

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 4 'Custom role "App Operator" instead of Owner (deployed by Bicep in Step 1: bicep/modules/custom-role.bicep)'
Write-Host '  Restart and slot swap only. No write, no delete, no access management. Assigned to the contractor.'

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 5 'Administrative units: Dublin help desk, and a restricted management AU for executives'
function Get-AuByName { param($Name)
    $f = [uri]::EscapeDataString("displayName eq '$Name'")
    @((Invoke-Graph -Method GET -Path "v1.0/directory/administrativeUnits?`$filter=$f").value) | Select-Object -First 1 }
function Add-AuMembers { param($Au, [string[]] $Upns)
    if (-not $Au) { return }
    $current = @((Invoke-Graph -Method GET -Path "v1.0/directory/administrativeUnits/$($Au.id)/members?`$select=id").value).id
    foreach ($upn in $Upns) {
        $u = Get-UserByUpn -Upn $upn
        if ($u -and $u.id -notin $current) {
            Invoke-Graph -Method POST -Path "v1.0/directory/administrativeUnits/$($Au.id)/members/`$ref" -What "add $upn to $($Au.displayName)" `
                -Body @{ '@odata.id' = "https://graph.microsoft.com/v1.0/directoryObjects/$($u.id)" } | Out-Null
        }
    } }

$dublin = Get-AuByName $cfg.DublinAuName
if (-not $dublin) {
    $dublin = Invoke-Graph -Method POST -Path 'v1.0/directory/administrativeUnits' -What "AU $($cfg.DublinAuName)" `
        -Body @{ displayName = $cfg.DublinAuName; description = 'Dublin staff. Help desk is scoped here (T1-02 lab).' }
}
Add-AuMembers -Au $dublin -Upns (Get-TestUser $cfg 'dublin')
$hd = Get-UserByUpn -Upn @(Get-TestUser $cfg 'helpdesk')[0]
if ($dublin -and $hd) {
    $scope = "/administrativeUnits/$($dublin.id)"
    $f = [uri]::EscapeDataString("principalId eq '$($hd.id)' and roleDefinitionId eq '$($R.HelpdeskAdministrator)'")
    $existing = @((Invoke-Graph -Method GET -Path "v1.0/roleManagement/directory/roleAssignments?`$filter=$f").value) | Where-Object { $_.directoryScopeId -eq $scope }
    if (-not $existing) {
        Invoke-Graph -Method POST -Path 'v1.0/roleManagement/directory/roleAssignments' -What 'Helpdesk Administrator scoped to the Dublin AU' `
            -Body @{ roleDefinitionId = $R.HelpdeskAdministrator; principalId = $hd.id; directoryScopeId = $scope } | Out-Null
    }
}

$exec = Get-AuByName $cfg.ExecRmauName
if (-not $exec) {
    try {
        # isMemberManagementRestricted can only be set at creation (facts.md P14). Property name confirmed live (facts.md L6).
        $exec = Invoke-Graph -Method POST -Path 'v1.0/directory/administrativeUnits' -What "restricted management AU $($cfg.ExecRmauName)" `
            -Body @{ displayName = $cfg.ExecRmauName; description = 'Executive accounts. Only admins assigned HERE can change them.'; isMemberManagementRestricted = $true }
    } catch {
        Write-Portal "Create '$($cfg.ExecRmauName)' with 'Restricted management administrative unit = Yes' (guide Step 5). API said: $($_.Exception.Message)"
    }
}
Add-AuMembers -Au $exec -Upns (Get-TestUser $cfg 'exec')

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 6 'Over-privilege review (Defender CSPM CIEM) and the best-practice counts'
Write-Portal 'Defender for Cloud > Recommendations, filter Identity and access; right-size what the contractor holds (guide Step 6).'
$gaActive = @(Get-ActiveRoleAssignments -RoleId $R.GlobalAdministrator).Count
$gaEligible = @(Get-EligibleRoleSchedules -RoleId $R.GlobalAdministrator).Count
$subOwners = @(Invoke-AzList role assignment list --role Owner --scope "/subscriptions/$($cfg.SubscriptionId)").Count
Write-Host "  Global Administrator: $gaActive active, $gaEligible eligible (guidance: fewer than five people)."
Write-Host "  Subscription Owners: $subOwners (guidance: three at most)."

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 7 'Access reviews for privileged roles and guests'
Write-Portal 'PIM > Microsoft Entra roles > Access reviews > New: Global Administrator + Privileged Role Administrator, quarterly (guide Step 7). No documented Graph example for directory roles (facts.md L5). Needs Entra ID Governance.'

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 8 'Protected actions: deleting or changing Conditional Access needs a fresh phishing-resistant sign-in'
Set-AuthContext -Id $cfg.ProtectedActionsAuthContextId -DisplayName "$($cfg.Prefix) Protected actions" `
    -Description 'Bound to Conditional Access and named-location changes (T1-02 lab).'
Set-CaPolicy -Policy @{
    displayName   = "$($cfg.Prefix) Protected actions require phishing-resistant MFA"
    state         = $caState
    conditions    = @{
        users        = @{ includeUsers = @('All'); excludeUsers = @($bgIds) }
        applications = @{ includeAuthenticationContextClassReferences = @($cfg.ProtectedActionsAuthContextId) }
        clientAppTypes = @('all')
    }
    grantControls = @{ operator = 'OR'; authenticationStrength = @{ id = $cfg.PhishingResistantStrengthId } }
}
Write-Portal "Roles & admins > Protected actions > Add: bind '$($cfg.ProtectedActionsAuthContextId)' to conditionalAccessPolicies delete/update/create and namedLocations (guide Step 8). Only a read API is documented (facts.md L7); verify.ps1 reads it back."

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 9 'Delete lock on the production resource group (deployed by Bicep in Step 1: bicep/modules/lock.bicep)'
Write-Host '  Even an Owner cannot delete a locked resource. But an Owner CAN remove the lock. Approval (Step 3) is the gate.'

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 10 'Bulk cleanup: standing assignments -> eligible or removed, from a CSV (convert-to-eligible.ps1)'
# Seed the "old world" for the demo: two standing Security Reader assignments that the CSV then cleans up.
foreach ($upn in @(@(Get-TestUser $cfg 'admin')[1], @(Get-TestUser $cfg 'helpdesk')[0])) {
    $u = Get-UserByUpn -Upn $upn
    if (-not $u) { continue }
    $seeded = Join-Path $script:StateDir 'bulk-seeded.txt'
    if ((Test-Path $seeded) -and ((Get-Content $seeded) -contains $upn)) { continue }   # seed once only
    if (-not (Get-ActiveRoleAssignments -RoleId $R.SecurityReader -PrincipalId $u.id)) {
        Invoke-Graph -Method POST -Path 'v1.0/roleManagement/directory/roleAssignments' -What "seed: standing Security Reader for $upn" `
            -Body @{ roleDefinitionId = $R.SecurityReader; principalId = $u.id; directoryScopeId = '/' } | Out-Null
        if (-not $WhatIfPreference) { Add-Content -Path $seeded -Value $upn }
    }
}
& (Join-Path $PSScriptRoot 'convert-to-eligible.ps1') -WhatIf:$WhatIfPreference -SkipConnect

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 11 'Conditional Access optimization agent (Security Copilot)'
Write-Portal 'Entra admin center > Agents > Conditional Access optimization agent: start it, review its suggestions. New policies it suggests are created in report-only; it changes existing policies only when you approve (facts.md P21). Needs Entra ID P1 and Security Copilot SCUs.'

Write-Host "`nDone. Next: .\verify.ps1   (it reads everything back and prints PASS / FAIL / MANUAL per step)" -ForegroundColor Green
