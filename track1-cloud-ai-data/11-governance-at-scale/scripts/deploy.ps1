# Deploys the guardrails. Moves the test subscription under the lab's management group.
# -BreakIt leaves the landing zone in Audit. -WhatIf shows the plan.
[CmdletBinding(SupportsShouldProcess)] param([switch]$BreakIt)
. "$PSScriptRoot\common.ps1"
if (-not $PSCmdlet.ShouldProcess("subscription and $($Cfg.ResourceGroup)", 'create management groups, move subscription, assign policy')) { return }

# Step 1 · Management groups (landing zone shape)
az account management-group create --name $Cfg.TopGroup --display-name 'Ravensworth Freight' -o none; Assert-Ok 'top group'
az account management-group create --name $Cfg.ZonesGroup --display-name 'Landing zones' --parent $Cfg.TopGroup -o none; Assert-Ok 'zones group'
az account management-group create --name $Cfg.CorpGroup --display-name 'Corp' --parent $Cfg.ZonesGroup -o none; Assert-Ok 'corp group'

# Step 2 · The subscription inherits from here on
az account management-group subscription add --name $Cfg.CorpGroup --subscription $Sub -o none; Assert-Ok 'move subscription'

# Steps 3 to 5 · Definitions and audit
$params = Write-JsonParam 'guardrails' @{ allowedLocations = @($Cfg.AllowedLocations); approvedModelAssetIds = @($Cfg.ApprovedModels); approvedModelNames = @($Cfg.ApprovedModel) }
$id = az deployment mg create -m $Cfg.TopGroup -l $Cfg.Location -n t111-guardrails -f "$Here\bicep\guardrails.bicep" `
    -p $params --query properties.outputs.initiativeId.value -o tsv
Assert-Ok 'guardrails.bicep'

# Steps 6 to 10 · Landing zone
$end = "$State\exemption-end.txt"
if (-not (Test-Path $end)) { (Get-Date).ToUniversalTime().AddDays($Cfg.ExemptionDays).ToString('yyyy-MM-ddT00:00:00Z') | Set-Content $end }
$params = Write-JsonParam 'landing' @{
    initiativeId = $id; allowedLocations = @($Cfg.AllowedLocations); approvedModelAssetIds = @($Cfg.ApprovedModels); approvedModelNames = @($Cfg.ApprovedModel)
    enforce = (-not $BreakIt); exemptionExpiresOn = "$(Get-Content $end)"
    legacyStorageName = (Get-LabName 'Microsoft.Storage/storageAccounts')
    workspaceName = (Get-LabName 'Microsoft.OperationalInsights/workspaces')
}
az deployment group create -g $Cfg.ResourceGroup -n t111-landing -f "$Here\bicep\landing.bicep" -p $params -o none; Assert-Ok 'landing.bicep'
Write-Host 'Deployed. Give new assignments 15 minutes, then run remediate.ps1, try-bad.ps1 and verify.ps1.'
