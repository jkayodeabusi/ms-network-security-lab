<#
.SYNOPSIS
    T1·03 · Securing Azure Workload Identities with Managed Identities and Federated Credentials.
    Builds the same end state as guide/click-through.md, step for step.

.DESCRIPTION
    Step 1 review-grants.ps1 and Step 2 revoke-app.ps1 are scripts of their own: run them first, and every week after.
    This script does Steps 3 to 8. Step 9 (app governance) is portal only.

    TENANT-WIDE WARNING: Step 3 (user consent) and Step 4 (admin consent workflow) change the whole tenant.
    The settings they replace are saved first in state/, and teardown.ps1 puts them back.
    RUN IN A DEV OR TRIAL TENANT ONLY.

    Safe by default:
      - Every change supports -WhatIf.
      - The "no new secrets" policy is linked to the lab app only.
      - Conditional Access for workload identities is OFF (it needs Workload ID Premium), and report-only when you turn it on.
        -Enforce switches it to block.

    Needs: Azure CLI with Bicep, Microsoft.Graph.Authentication. Run as Global Administrator of the DEV tenant and
    Owner of the TEST subscription. Steps 1 to 7 need no paid Entra licence.

.EXAMPLE
    .\deploy.ps1 -WhatIf
    .\deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Enforce, [switch] $ConsentOnly)   # -ConsentOnly: Steps 3 and 4, then stop (the break-it)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg
az account set --subscription $cfg.SubscriptionId | Out-Null
$appName = "$($cfg.Prefix) $script:SyncAppName"

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 3 'Limit what users can say yes to'
$graphSp = @(Get-GraphAll -Path "v1.0/servicePrincipals?`$filter=appId eq '$script:GraphAppId'")[0]
$classPath = "v1.0/servicePrincipals/$($graphSp.id)/delegatedPermissionClassifications"
$classified = @(Get-GraphAll -Path $classPath)
Save-Snapshot -Name 'classifications' -Value @($classified)
# 3a. Which permissions count as "low impact". The consent policy below only allows these.
foreach ($name in $cfg.LowImpactScopes) {
    if ($classified.permissionName -contains $name) { continue }
    $scope = $graphSp.oauth2PermissionScopes | Where-Object { $_.value -eq $name }
    Invoke-Graph -Method POST -Path $classPath -What "classify $name as low impact" -Body @{
        permissionId = $scope.id; permissionName = $name; classification = 'low' } | Out-Null
}
# Marks that are not in config: remove the ones added since the first run, report the ones that were there before.
$first = @(Get-Content (Join-Path $script:StateDir 'classifications-before.json') -Raw -Encoding UTF8 -ErrorAction SilentlyContinue | ConvertFrom-Json | ForEach-Object { $_.permissionName })
foreach ($x in @($classified | Where-Object { $_.permissionName -notin $cfg.LowImpactScopes })) {
    if ($x.permissionName -in $first) { Write-Warning "Also classified, from before this lab: $($x.permissionName). Check it."; continue }
    Invoke-Graph -Method DELETE -Path "$classPath/$($x.id)" -What "low-impact mark on $($x.permissionName), not in config" | Out-Null
    if (-not $WhatIfPreference) { Write-Host "  removed low-impact mark: $($x.permissionName)" }
}

# 3b. The setting itself. Anything that isn't about users consenting for themselves is kept.
$auth = Invoke-Graph -Method GET -Path 'v1.0/policies/authorizationPolicy'
Save-Snapshot -Name 'authorization-policy' -Value $auth
$keep = @($auth.defaultUserRolePermissions.permissionGrantPoliciesAssigned | Where-Object { $_ -and $_ -notlike 'ManagePermissionGrantsForSelf.*' })
$want = @($keep) + @(if ($cfg.UserConsentPolicy) { "ManagePermissionGrantsForSelf.$($cfg.UserConsentPolicy)" })
Write-Host "  before: $((Get-UserConsentPolicies $auth) -join ', ')"
Write-Host "  want:   $(if ($cfg.UserConsentPolicy) { $cfg.UserConsentPolicy } else { 'no user consent' })"
Invoke-Graph -Method PATCH -Path 'v1.0/policies/authorizationPolicy' -What "TENANT-WIDE user consent -> $($cfg.UserConsentPolicy)" -Body @{
    defaultUserRolePermissions = @{ permissionGrantPoliciesAssigned = @($want) } } | Out-Null
# Read it back: Entra can accept a value and report another one (seen live on 2026-12-25 with microsoft-user-default-legacy).
if (-not $WhatIfPreference) { Write-Host "  stored: $((Get-UserConsentPolicies (Invoke-Graph -Method GET -Path 'v1.0/policies/authorizationPolicy')) -join ', ')" }
Write-Host '  This only affects NEW consents. Old ones stay until you revoke them (Step 2).'

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 4 'Give people somewhere to ask: the admin consent workflow'
$consent = Invoke-Graph -Method GET -Path 'v1.0/policies/adminConsentRequestPolicy'
Save-Snapshot -Name 'admin-consent-request-policy' -Value $consent
$reviewerUpns = @(if ($cfg.ReviewerUpns) { $cfg.ReviewerUpns } else { $cfg.OperatorUpn })
$reviewers = foreach ($r in $reviewerUpns) {
    $u = Get-UserByUpn -Upn $r
    if (-not $u) { throw 'A reviewer in config was not found in the tenant.' }
    @{ query = "/users/$($u.id)"; queryType = 'MicrosoftGraph' }
}
Invoke-Graph -Method PUT -Path 'v1.0/policies/adminConsentRequestPolicy' -What "TENANT-WIDE admin consent requests on, $(@($reviewers).Count) reviewer(s)" -Body @{
    isEnabled = $true; notifyReviewers = $true; remindersEnabled = $true
    requestDurationInDays = $cfg.RequestExpiresDays; reviewers = @($reviewers) } | Out-Null
Write-Host '  It can take up to an hour to show for users. A reviewer also needs a role that can grant consent.'
if ($ConsentOnly) { Write-Host "`nSteps 3 and 4 done, the rest skipped (-ConsentOnly). Check it: .\verify.ps1"; return }

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 5 'A managed identity with one read role, and storage with its keys switched off (Bicep)'
Write-Step 6 'The app trusts that identity instead of a secret (Graph Bicep), then a proof with no secret'
$aiApp = Get-ByName -Type applications -DisplayName "$($cfg.Prefix) $script:AiAppName"
function Deploy-Main {
    param([bool] $Proof, [string] $Run = 'a')
    for ($try = 1; $try -le 4; $try++) {
        $out = az deployment group create --resource-group $cfg.ResourceGroup --name 't103-main' `
            --template-file (Join-Path $script:LabRoot 'bicep/main.bicep') `
            --parameters "prefix=$($cfg.Prefix)" "runProof=$($Proof.ToString().ToLower())" "proofRun=$Run" "untrustedAppId=$($aiApp.appId)" `
            --query 'properties.outputs' --output json --only-show-errors
        if ($LASTEXITCODE -eq 0 -and $out) { return ($out -join "`n") | ConvertFrom-Json }
        if ($try -lt 4) { Write-Warning "Attempt $try failed. NotFound = Entra replication. Retrying in 30 s..."; Start-Sleep -Seconds 30 }
    }
    throw 'Bicep deployment failed. See the az output above.'
}
if ($PSCmdlet.ShouldProcess("$($cfg.ResourceGroup): managed identity, storage, federated credential, proof container", 'deploy')) {
    az group create --name $cfg.ResourceGroup --location $cfg.Location --only-show-errors | Out-Null
    # A new subscription may not have these switched on yet (seen live 2026-12-25). Free, and safe to repeat.
    foreach ($ns in 'Microsoft.Storage', 'Microsoft.ManagedIdentity', 'Microsoft.ContainerInstance') { az provider register --namespace $ns --wait --only-show-errors }
    $null = Deploy-Main -Proof $false
    # A new federated credential and a new role need a few minutes to spread, so the proof may need a second try.
    foreach ($attempt in 1..3) {
        Write-Host "  Waiting 2 minutes for the trust and the role to spread, then proof run $attempt..."
        Start-Sleep -Seconds 120
        $run = 'r' + (Get-Date -Format 'HHmmss')   # a letter first, or az reads it as a number
        $null = Deploy-Main -Proof $true -Run $run
        $name = "ci-t103-proof-$run"
        for ($i = 0; $i -lt 30; $i++) {
            $state = az container show --resource-group $cfg.ResourceGroup --name $name --query 'containers[0].instanceView.currentState.state' --output tsv --only-show-errors
            if ($state -eq 'Terminated') { break }
            Start-Sleep -Seconds 10
        }
        $log = @(az container logs --resource-group $cfg.ResourceGroup --name $name --only-show-errors)
        $log | ForEach-Object { Write-Host "  $_" }
        $log | Set-Content -Path (Join-Path $script:StateDir 'proof.txt') -Encoding UTF8
        az container delete --resource-group $cfg.ResourceGroup --name $name --yes --only-show-errors | Out-Null
        if ($log -contains 'PROOF OK') { break }
    }
    if ($log -notcontains 'PROOF OK') { throw 'The no-secret sign-in did not pass, so the old client secret was left alone. Read state/proof.txt.' }
}

# The new way works, so the old secret goes. Never the other way round.
$app = Get-ByName -Type applications -DisplayName $appName
foreach ($pc in @($app.passwordCredentials | Where-Object { $_ })) {
    Invoke-Graph -Method POST -Path "v1.0/applications/$($app.id)/removePassword" -Body @{ keyId = $pc.keyId } -What "client secret on '$appName' (delete)" | Out-Null
    if (-not $WhatIfPreference) { Write-Host '  Old client secret deleted' }
}

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 7 'No new secrets on this app'
$pol = @(Get-GraphAll -Path 'v1.0/policies/appManagementPolicies' | Where-Object { $_.displayName -eq $cfg.SecretPolicyName })[0]
$body = @{
    displayName = $cfg.SecretPolicyName; isEnabled = $true
    description = 'Blocks new client secrets on the apps it is linked to. Use a managed identity or a federated credential.'
    restrictions = @{ passwordCredentials = @(@{ restrictionType = 'passwordAddition'; state = 'enabled'; maxLifetime = $null
                                                 restrictForAppsCreatedAfterDateTime = '2019-01-01T00:00:00Z' }) }
}
if ($pol) { Invoke-Graph -Method PATCH -Path "v1.0/policies/appManagementPolicies/$($pol.id)" -Body $body -What 'no-secrets policy (update)' | Out-Null }
else { $pol = Invoke-Graph -Method POST -Path 'v1.0/policies/appManagementPolicies' -Body $body -What 'no-secrets policy (create)' }
if ($app -and $pol) {
    $linked = @(Get-GraphAll -Path "v1.0/applications/$($app.id)/appManagementPolicies")
    if ($linked.id -notcontains $pol.id) {
        Invoke-Graph -Method POST -Path "v1.0/applications/$($app.id)/appManagementPolicies/`$ref" -What "link the policy to '$appName'" -Body @{
            '@odata.id' = "https://graph.microsoft.com/v1.0/policies/appManagementPolicies/$($pol.id)" } | Out-Null
    }
}

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 8 'Conditional Access for the app itself'
if (-not $cfg.EnableWorkloadIdCa) {
    Write-Host '  SKIPPED: needs Workload ID Premium. Turn on EnableWorkloadIdCa in config when the tenant has it.' -ForegroundColor Yellow
} else {
    $sp = Get-ByName -Type servicePrincipals -DisplayName $appName
    $locName = "$($cfg.Prefix) Payroll sync addresses"
    $loc = @(Get-GraphAll -Path 'v1.0/identity/conditionalAccess/namedLocations' | Where-Object { $_.displayName -eq $locName })[0]
    if (-not $loc) {
        $loc = Invoke-Graph -Method POST -Path 'v1.0/identity/conditionalAccess/namedLocations' -What "named location '$locName'" -Body @{
            '@odata.type' = '#microsoft.graph.ipNamedLocation'; displayName = $locName; isTrusted = $false
            ipRanges = @($cfg.AllowedIpRanges | ForEach-Object { @{ '@odata.type' = '#microsoft.graph.iPv4CidrRange'; cidrAddress = $_ } }) }
    }
    if ($sp -and $loc) {
        $caName = "$($cfg.Prefix) Block payroll sync outside its addresses"
        $ca = @{
            displayName = $caName
            state = if ($Enforce) { 'enabled' } else { 'enabledForReportingButNotEnforced' }
            conditions = @{
                applications = @{ includeApplications = @('All') }
                clientApplications = @{ includeServicePrincipals = @($sp.id) }   # enterprise app object ID, not the app registration's
                locations = @{ includeLocations = @('All'); excludeLocations = @($loc.id) }
            }
            grantControls = @{ operator = 'OR'; builtInControls = @('block') }    # block is the only control for workload identities
        }
        $old = @(Get-GraphAll -Path 'v1.0/identity/conditionalAccess/policies' | Where-Object { $_.displayName -eq $caName })[0]
        if ($old) { Invoke-Graph -Method PATCH -Path "v1.0/identity/conditionalAccess/policies/$($old.id)" -Body $ca -What "$caName ($($ca.state))" | Out-Null }
        else { Invoke-Graph -Method POST -Path 'v1.0/identity/conditionalAccess/policies' -Body $ca -What "$caName ($($ca.state))" | Out-Null }
    }
}

Write-Step 9 'App governance: something that keeps watching'
Write-Portal 'turn on app governance and create the over-privileged app policy (guide Step 9). It can take up to 10 hours to start.'
Write-Host "`nDone. Check it: .\verify.ps1"
