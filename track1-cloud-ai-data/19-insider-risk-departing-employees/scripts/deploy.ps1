<#
.SYNOPSIS
    T1·19 · Builds everything that has a supported API. The Insider Risk screens themselves are portal only (guide).

.DESCRIPTION
    Step 1 role groups and audit check · Step 2 the HR connector's app · Step 5 DLP rule and Conditional Access policy that read the insider
    risk level · Step 6 audit retention.
    Safe by default: the DLP policy is in simulation, the Conditional Access policy is report-only and covers only the lab's leavers.
    -Enforce turns both on. Don't use it outside a throwaway tenant.
    Graph scopes: Application.ReadWrite.All, Group.Read.All, Policy.Read.All, Policy.ReadWrite.ConditionalAccess
    Roles: Compliance Administrator and Conditional Access Administrator, or Global Administrator of the dev tenant.
.EXAMPLE
    .\deploy.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Enforce)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -Scopes 'Application.ReadWrite.All', 'Group.Read.All', 'Policy.Read.All', 'Policy.ReadWrite.ConditionalAccess'

Invoke-PurviewPart Deploy -Enforce:$Enforce      # steps 1 and 6, and the DLP half of step 5

Write-Step 2 "The HR connector's app"
$app = Get-OneByName -Path 'applications' -Name $script:AppName
if (-not $app) { $app = Invoke-Graph -Method POST -Path 'v1.0/applications' -What 'app: HR connector' -Body @{ displayName = (Get-LabName $script:AppName); signInAudience = 'AzureADMyOrg' } }
if ($app) {
    if (-not (Get-OneByName -Path 'servicePrincipals' -Name $script:AppName)) {
        Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path 'v1.0/servicePrincipals' -What 'service principal' -Body @{ appId = $app.appId } } | Out-Null
    }
    Write-Host "  Paste this application ID into the connector: $($app.appId)"
}
Write-Portal 'create the connector and copy its job ID into config.local.psd1 (guide, Step 2). Then run upload-hr.ps1.'

Write-Step 3 'Insider Risk settings'; Write-Portal 'privacy, indicators, timeframes, sharing (guide, Step 3)'
Write-Step 4 'The policy';             Write-Portal 'Data theft by departing users (guide, Step 4)'

Write-Step 5 'Adaptive Protection: Conditional Access'
$state = if ($Enforce) { 'enabled' } else { 'enabledForReportingButNotEnforced' }
$ca = Get-CaPolicy
$group = Get-OneByName -Path 'groups' -Name $script:GroupName
if (-not $group) { Write-Warning 'The leavers group is missing. Run plant-before.ps1, then this again. Conditional Access skipped.' }
elseif (-not $ca) {
    Invoke-Graph -Method POST -Path 'v1.0/identity/conditionalAccess/policies' -What "Conditional Access policy ($state)" -Body @{
        displayName = (Get-LabName $script:CaName); state = $state
        conditions = @{ clientAppTypes = @('all'); users = @{ includeGroups = @($group.id) }; applications = @{ includeApplications = @('All') }; insiderRiskLevels = 'elevated' }
        grantControls = @{ operator = 'OR'; builtInControls = @('block') } } | Out-Null
} elseif ($Enforce) { Invoke-Graph -Method PATCH -Path "v1.0/identity/conditionalAccess/policies/$($ca.id)" -What 'enforce Conditional Access' -Body @{ state = 'enabled' } | Out-Null }
Write-Portal 'choose what earns each level and turn Adaptive Protection on (guide, Step 5)'

Write-Host "`nNext: guide steps 2 to 5 in the portal, then .\upload-hr.ps1"
