<#
.SYNOPSIS
    T1·01 · Phishing-Resistant Sign-In with Microsoft Entra Passkeys and Conditional Access. Builds the same end state as guide/click-through.md, step for step.

.DESCRIPTION
    Safe by default:
      - Conditional Access policies are created in REPORT-ONLY (enabledForReportingButNotEnforced).
      - -Enforce switches them to On, but only after checking that YOU have a phishing-resistant method registered.
      - -WhatIf shows every change without making it.
    Before changing them, the authentication-method settings are saved to state/authmethods-before.json, so
    teardown.ps1 can put them back.

    Needs: a DEV/TRIAL tenant with Entra ID P2 (risk policies) and Intune (compliance), Azure CLI with Bicep, and
    Microsoft.Graph.Authentication. Run as a Global Administrator of the DEV tenant, or as these roles combined:
    Conditional Access Admin, Authentication Policy Admin, User Admin and Intune Admin.

.EXAMPLE
    .\deploy.ps1 -WhatIf          # preview
    .\deploy.ps1                  # deploy, CA in report-only
    .\deploy.ps1 -IssueTap        # also issue a one-time TAP to each pilot user for passkey onboarding
    .\deploy.ps1 -Enforce         # turn the CA policies on (after you've watched report-only results)
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch] $Enforce,
    [switch] $IssueTap
)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg
Assert-TenantPlans -Plans @{ AAD_PREMIUM = 'Entra ID P1: Conditional Access'; AAD_PREMIUM_P2 = 'Entra ID P2: risk-based policies, Steps 11-12'; INTUNE_A = 'Intune: device compliance, Step 7' }
$caState = if ($Enforce) { 'enabled' } else { 'enabledForReportingButNotEnforced' }

if ($Enforce) {
    # You're in the admin roles of Step 9. Before enforcing, make sure YOU can still sign in afterwards.
    $mine = Invoke-Graph -Method GET -Path 'v1.0/me/authentication/methods'
    $strong = @($mine.value) | Where-Object { $_.'@odata.type' -in '#microsoft.graph.fido2AuthenticationMethod', '#microsoft.graph.windowsHelloForBusinessAuthenticationMethod', '#microsoft.graph.x509CertificateAuthenticationMethod' }
    if (-not $strong) { throw 'You have no phishing-resistant method registered. Register a passkey first, then run -Enforce again.' }
}

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 1 'Pilot users (PowerShell) and groups (Graph Bicep)'
# Users can't be created in Graph Bicep (facts F3), so they're created here. Passwords are random and thrown away,
# because pilot users onboard with a Temporary Access Pass and register a passkey. Nobody ever knows a password.
$pilotUpns = @()
foreach ($u in $cfg.PilotUsers) {
    $upn = "$($u.Alias)@$($cfg.UpnSuffix)"
    $pilotUpns += $upn
    if (-not (Get-UserByUpn -Upn $upn)) {
        $pw = -join ((48..57) + (65..90) + (97..122) + (33, 35, 36, 37, 42) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
        Invoke-Graph -Method POST -Path 'v1.0/users' -What "user $upn" -Body @{
            accountEnabled    = $true
            displayName       = $u.DisplayName
            mailNickname      = $u.Alias
            userPrincipalName = $upn
            usageLocation     = $cfg.UsageLocation
            passwordProfile   = @{ forceChangePasswordNextSignIn = $true; password = $pw }
        } | Out-Null
        $pw = $null
    }
}
foreach ($bg in $cfg.BreakGlassUpns) {
    if (-not (Get-UserByUpn -Upn $bg)) { throw "Break-glass account '$bg' not found. Create it yourself first (guide Step 1)." }
}

# Graph Bicep: groups. The RG only runs the deployment and stays empty.
$bicepDir   = Join-Path $script:LabRoot 'bicep'
$paramsFile = Join-Path $script:StateDir 'bicep.parameters.json'
@{
    '$schema'      = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'
    contentVersion = '1.0.0.0'
    parameters     = @{
        pilotUserUpns  = @{ value = $pilotUpns }
        breakGlassUpns = @{ value = @($cfg.BreakGlassUpns) }
        prefix         = @{ value = $cfg.Prefix }
    }
} | ConvertTo-Json -Depth 10 | Set-Content -Path $paramsFile -Encoding UTF8 -WhatIf:$false

az account set --subscription $cfg.SubscriptionId | Out-Null
if ($PSCmdlet.ShouldProcess("resource group $($cfg.ResourceGroup) + Graph Bicep groups", 'deploy')) {
    az group create --name $cfg.ResourceGroup --location $cfg.Location --only-show-errors | Out-Null
    # Graph Bicep creates a group, then reads it straight back. Entra replicates new objects with a short delay, so
    # that read can return NotFound on a first run (seen live 2026-12-16). The template is create-or-update, so a
    # retry is safe: it finds the group and finishes the members.
    for ($try = 1; $try -le 3; $try++) {
        $out = az deployment group create --resource-group $cfg.ResourceGroup --name 't101-groups' `
            --template-file (Join-Path $bicepDir 'main.bicep') --parameters "@$paramsFile" `
            --query 'properties.outputs' --output json --only-show-errors | ConvertFrom-Json
        if ($LASTEXITCODE -eq 0 -and $out) { break }
        if ($try -lt 3) { Write-Warning "Deployment attempt $try failed (often Entra replication). Retrying in 30 s..."; Start-Sleep -Seconds 30 }
    }
    if ($LASTEXITCODE -ne 0 -or -not $out) { throw 'Graph Bicep deployment failed. Run it again with --debug to see why.' }
    $pilotGroupId = $out.claimsPilotGroupId.value
    $bgGroupId    = $out.breakGlassGroupId.value
} else {
    if ((az group exists --name $cfg.ResourceGroup --only-show-errors) -eq 'true') {
        az deployment group what-if --resource-group $cfg.ResourceGroup --template-file (Join-Path $bicepDir 'main.bicep') `
            --parameters "@$paramsFile" --only-show-errors
    } else { Write-Host "  (WhatIf) Bicep what-if needs resource group $($cfg.ResourceGroup), which doesn't exist yet. It shows on the next preview after the first deploy." }
    $pilotGroupId = '<claims-pilot-group-id>'; $bgGroupId = '<break-glass-group-id>'
}
@{ pilotGroupId = $pilotGroupId; breakGlassGroupId = $bgGroupId } | ConvertTo-Json |
    Set-Content (Join-Path $script:StateDir 'groups.json') -Encoding UTF8

# Snapshot the authentication methods policy before touching it (teardown restores from this file).
$snapPath = Join-Path $script:StateDir 'authmethods-before.json'
if (-not (Test-Path $snapPath)) {
    Invoke-Graph -Method GET -Path 'v1.0/policies/authenticationMethodsPolicy' | ConvertTo-Json -Depth 20 |
        Set-Content $snapPath -Encoding UTF8
}

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 2 'Passkeys (FIDO2) for the claims pilot'
$fido = Get-MethodConfig -ODataType '#microsoft.graph.fido2AuthenticationMethodConfiguration'
Invoke-Graph -Method PATCH -Path 'v1.0/policies/authenticationMethodsPolicy/authenticationMethodConfigurations/fido2' `
    -What 'Passkeys (FIDO2): enable for claims pilot' -Body @{
    '@odata.type'                    = '#microsoft.graph.fido2AuthenticationMethodConfiguration'
    state                            = 'enabled'
    isSelfServiceRegistrationAllowed = $true
    includeTargets                   = (Add-GroupTarget -Existing $fido.includeTargets -GroupId $pilotGroupId -Include)
} | Out-Null
# Passkey type (device-bound vs synced) is set on the tenant's passkey profile. That change is tenant-wide, so it's a
# guide-only design choice in this lab (facts F13).

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 3 'Temporary Access Pass: one-time, short-lived, for onboarding'
$tap = Get-MethodConfig -ODataType '#microsoft.graph.temporaryAccessPassAuthenticationMethodConfiguration'
Invoke-Graph -Method PATCH -Path 'v1.0/policies/authenticationMethodsPolicy/authenticationMethodConfigurations/temporaryAccessPass' `
    -What 'Temporary Access Pass: enable for claims pilot' -Body @{
    '@odata.type'            = '#microsoft.graph.temporaryAccessPassAuthenticationMethodConfiguration'
    state                    = 'enabled'
    isUsableOnce             = $cfg.Tap.IsUsableOnce
    defaultLifetimeInMinutes = $cfg.Tap.DefaultLifetimeInMinutes
    minimumLifetimeInMinutes = $cfg.Tap.MinimumLifetimeInMinutes
    maximumLifetimeInMinutes = $cfg.Tap.MaximumLifetimeInMinutes
    defaultLength            = $cfg.Tap.DefaultLength
    includeTargets           = (Add-GroupTarget -Existing $tap.includeTargets -GroupId $pilotGroupId -Include)
} | Out-Null

if ($IssueTap) {
    foreach ($upn in $pilotUpns) {
        $r = Invoke-Graph -Method POST -Path "v1.0/users/$upn/authentication/temporaryAccessPassMethods" `
            -What "TAP for $upn" -Body @{ isUsableOnce = $true; lifetimeInMinutes = $cfg.Tap.DefaultLifetimeInMinutes }
        if ($r) { Write-Host "  TAP for $upn (one-time, $($cfg.Tap.DefaultLifetimeInMinutes) min): $($r.temporaryAccessPass)" -ForegroundColor Yellow }
    }
}

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 4 'Remove SMS and voice for the claims pilot (phishable methods)'
foreach ($t in '#microsoft.graph.smsAuthenticationMethodConfiguration', '#microsoft.graph.voiceAuthenticationMethodConfiguration') {
    $m = Get-MethodConfig -ODataType $t
    if (-not $m) { continue }
    Invoke-Graph -Method PATCH -Path "v1.0/policies/authenticationMethodsPolicy/authenticationMethodConfigurations/$($m.id)" `
        -What "$($m.id): exclude claims pilot" -Body @{
        '@odata.type'  = $t
        excludeTargets = (Add-GroupTarget -Existing $m.excludeTargets -GroupId $pilotGroupId)
    } | Out-Null
}

Write-Step 5 'Custom banned passwords: PORTAL ONLY (guide Step 5, facts F19)'
Write-Step 6 'SSPR with strong methods only: PORTAL ONLY (guide Step 6, facts F20)'

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 7 'Intune compliance: BitLocker, Secure Boot, code integrity, minimum OS'
$cpName = "$($cfg.Prefix) Windows compliance (claims)"
$f = [uri]::EscapeDataString("displayName eq '$cpName'")
$cp = @((Invoke-Graph -Method GET -Path "v1.0/deviceManagement/deviceCompliancePolicies?`$filter=$f").value) | Select-Object -First 1
if (-not $cp) {
    $cp = Invoke-Graph -Method POST -Path 'v1.0/deviceManagement/deviceCompliancePolicies' -What "compliance policy '$cpName'" -Body @{
        '@odata.type'           = '#microsoft.graph.windows10CompliancePolicy'
        displayName             = $cpName
        description             = 'T1-01 lab: devices claims agents may use'
        osMinimumVersion        = $cfg.Compliance.OsMinimumVersion
        bitLockerEnabled        = $cfg.Compliance.BitLockerEnabled
        secureBootEnabled       = $cfg.Compliance.SecureBootEnabled
        codeIntegrityEnabled    = $cfg.Compliance.CodeIntegrityEnabled
        # Required: exactly one 'block' action (facts F21). Mark non-compliant immediately.
        scheduledActionsForRule = @(@{
            ruleName                      = 'PasswordRequired'
            scheduledActionConfigurations = @(@{ actionType = 'block'; gracePeriodHours = 0 })
        })
    }
    if ($cp) {
        Invoke-Graph -Method POST -Path "v1.0/deviceManagement/deviceCompliancePolicies/$($cp.id)/assign" `
            -What "assign '$cpName' to claims pilot" -Body @{
            assignments = @(@{ target = @{ '@odata.type' = '#microsoft.graph.groupAssignmentTarget'; groupId = $pilotGroupId } })
        } | Out-Null
    }
}

# ─────────────────────────────────────────────────────────────────────────────
# Conditional Access. Every policy excludes the break-glass group, plus anything in ExtraExcludeGroupNames.
# The correct value of ExtraExcludeGroupNames is EMPTY. The break-it changes exactly that one line in config.psd1.
$exclude = @($bgGroupId)
foreach ($n in $cfg.ExtraExcludeGroupNames) { $g = Get-GroupByName -DisplayName $n; if ($g) { $exclude += $g.id } }

Write-Step 8 'CA: block legacy authentication'
Set-CaPolicy -Policy @{
    displayName   = "$($cfg.Prefix) Block legacy authentication"
    state         = $caState
    conditions    = @{
        users          = @{ includeUsers = @('All'); excludeGroups = $exclude }
        applications   = @{ includeApplications = @('All') }
        clientAppTypes = @('exchangeActiveSync', 'other')                       # facts F6
    }
    grantControls = @{ operator = 'OR'; builtInControls = @('block') }
}

Write-Step 9 'CA: phishing-resistant MFA for claims staff and admins'
Set-CaPolicy -Policy @{
    displayName   = "$($cfg.Prefix) Require phishing-resistant MFA (claims + admins)"
    state         = $caState
    conditions    = @{
        users          = @{ includeGroups = @($pilotGroupId); includeRoles = @($cfg.AdminRoleTemplateIds); excludeGroups = $exclude }
        applications   = @{ includeApplications = @('All') }
        clientAppTypes = @('all')
    }
    # Authentication strength, not the 'mfa' grant. They can't be combined in one policy (facts F8).
    grantControls = @{ operator = 'OR'; authenticationStrength = @{ id = $cfg.PhishingResistantStrengthId } }
}

Write-Step 10 'CA: compliant device for claims staff (Windows)'
Set-CaPolicy -Policy @{
    displayName   = "$($cfg.Prefix) Require compliant device (claims, Windows)"
    state         = $caState
    conditions    = @{
        users          = @{ includeGroups = @($pilotGroupId); excludeGroups = $exclude }
        applications   = @{ includeApplications = @('All') }
        platforms      = @{ includePlatforms = @('windows') }
        clientAppTypes = @('all')
    }
    grantControls = @{ operator = 'OR'; builtInControls = @('compliantDevice') }   # facts F7
}

Write-Step 11 'CA: risky sign-in -> phishing-resistant MFA, every time'
# The legacy ID Protection risk policies retired on 2026-10-01. Risk lives in CA now (facts F10).
# Sign-in risk and user risk go in separate policies (facts F9).
Set-CaPolicy -Policy @{
    displayName     = "$($cfg.Prefix) Risky sign-in: phishing-resistant MFA"
    state           = $caState
    conditions      = @{
        users            = @{ includeGroups = @($pilotGroupId); excludeGroups = $exclude }
        applications     = @{ includeApplications = @('All') }
        signInRiskLevels = @($cfg.SignInRiskLevels)
        clientAppTypes   = @('all')
    }
    grantControls   = @{ operator = 'OR'; authenticationStrength = @{ id = $cfg.PhishingResistantStrengthId } }
    sessionControls = @{ signInFrequency = @{ isEnabled = $true; frequencyInterval = 'everyTime'; authenticationType = 'primaryAndSecondaryAuthentication' } }
}

Write-Step 12 'CA: high user risk -> secure password change'
Set-CaPolicy -Policy @{
    displayName     = "$($cfg.Prefix) High user risk: secure password change"
    state           = $caState
    conditions      = @{
        users          = @{ includeGroups = @($pilotGroupId); excludeGroups = $exclude }
        applications   = @{ includeApplications = @('All') }
        userRiskLevels = @($cfg.UserRiskLevels)
        clientAppTypes = @('all')
    }
    grantControls   = @{ operator = 'AND'; builtInControls = @('mfa', 'passwordChange') }
    sessionControls = @{ signInFrequency = @{ isEnabled = $true; frequencyInterval = 'everyTime'; authenticationType = 'primaryAndSecondaryAuthentication' } }
}

if ($cfg.StrictCae) {
    Write-Step 13 'CA: block outside the office, with strict location enforcement (CAE, beta, facts F11)'
    # Microsoft's pattern: a location-based BLOCK policy, plus "Strictly enforce location policies" in its session
    # controls, so Exchange/SharePoint also reject a token replayed from an IP outside the named location.
    # Test on a small group first (the claims pilot), and list EVERY egress IP your users use, or they get locked out.
    $cidrs = @($cfg.TrustedOfficeCidrs)
    if (-not $cidrs -or $cidrs -contains '203.0.113.0/24') {
        Write-Warning 'TrustedOfficeCidrs is still the documentation placeholder. Put your real egress IPs in config.local.psd1 before -Enforce, or the pilot is blocked everywhere.'
    }
    $locName = "$($cfg.Prefix) Office (trusted egress IPs)"
    $locBody = @{
        '@odata.type' = '#microsoft.graph.ipNamedLocation'
        displayName   = $locName
        isTrusted     = $true
        ipRanges      = @($cidrs | ForEach-Object {
            @{ '@odata.type' = $(if ($_ -like '*:*') { '#microsoft.graph.iPv6CidrRange' } else { '#microsoft.graph.iPv4CidrRange' }); cidrAddress = $_ } })
    }
    $loc = Get-NamedLocationByName -DisplayName $locName
    if ($loc) {
        Invoke-Graph -Method PATCH -Path "v1.0/identity/conditionalAccess/namedLocations/$($loc.id)" -Body $locBody -What "named location '$locName' (update)" | Out-Null
    } else {
        $loc = Invoke-Graph -Method POST -Path 'v1.0/identity/conditionalAccess/namedLocations' -Body $locBody -What "named location '$locName' (create)"
    }
    $locId = if ($loc) { $loc.id } else { '<named-location-id>' }

    # Graph refuses CAE session controls in report-only (error 1085, seen live 2026-12-16). So without -Enforce the
    # policy is created OFF, and -Enforce switches it on with the others.
    $caeState = if ($Enforce) { 'enabled' } else { 'disabled' }
    if (-not $Enforce) { Write-Host '  CAE controls cannot run in report-only, so this policy is created OFF. -Enforce turns it on.' }
    $caePolicy = @{
        displayName     = "$($cfg.Prefix) Strict CAE (claims)"
        state           = $caeState
        conditions      = @{
            users          = @{ includeGroups = @($pilotGroupId); excludeGroups = $exclude }
            applications   = @{ includeApplications = @('Office365') }
            locations      = @{ includeLocations = @('All'); excludeLocations = @($locId) }
            clientAppTypes = @('all')
        }
        grantControls   = @{ operator = 'OR'; builtInControls = @('block') }
        sessionControls = @{ continuousAccessEvaluation = @{ mode = 'strictLocation' } }   # 'strictEnforcement' was rolled back (Graph 1138)
    }
    # A brand-new named location can take a few seconds to replicate before a policy may reference it.
    for ($try = 1; $try -le 3; $try++) {
        try { Set-CaPolicy -Api 'beta' -Policy $caePolicy; break }
        catch { if ($try -eq 3) { throw }; Write-Warning "Step 13 attempt $try failed ($($_.Exception.Message.Split([Environment]::NewLine)[0])). Retrying in 20 s..."; Start-Sleep -Seconds 20 }
    }
}

Write-Step 14 'Help-desk Face Check (Verified ID): PORTAL ONLY in this lab (guide Step 14, facts F22)'

Write-Host "`nDone. CA state: $caState. Now run .\verify.ps1" -ForegroundColor Green
