# Builds the estate as the audit finds it. Run BEFORE deploy.ps1. -WhatIf shows the plan.
[CmdletBinding(SupportsShouldProcess)] param()
. "$PSScriptRoot\common.ps1"
if (-not $PSCmdlet.ShouldProcess($Cfg.ResourceGroup, 'create the ungoverned resources')) { return }

foreach ($p in 'Microsoft.CognitiveServices', 'Microsoft.Sql', 'Microsoft.OperationalInsights', 'Microsoft.PolicyInsights') {
    az provider register -n $p --wait; Assert-Ok "register $p"
}
# No owner tag on purpose: nobody owns this
az group create -n $Cfg.ResourceGroup -l $Cfg.Location --tags costCenter=CC-1000 -o none; Assert-Ok 'resource group'
$me = az ad signed-in-user show --query '{id:id,upn:userPrincipalName}' -o json | ConvertFrom-Json
$params = Write-JsonParam 'before' @{ adminLogin = $me.upn; adminObjectId = $me.id }
az deployment group create -g $Cfg.ResourceGroup -n t111-before -f "$Here\bicep\before.bicep" -p $params -o none; Assert-Ok 'before.bicep'

# The model somebody deployed without asking
$ai = Get-LabName 'Microsoft.CognitiveServices/accounts'
$ver = az cognitiveservices account list-models -g $Cfg.ResourceGroup -n $ai --query "[?name=='$($Cfg.BlockedModel)'].version | [0]" -o tsv
az cognitiveservices account deployment create -g $Cfg.ResourceGroup -n $ai --deployment-name shadow-model `
    --model-name $Cfg.BlockedModel --model-version $ver --model-format OpenAI --sku-name $Cfg.BlockedSku --sku-capacity 1 -o none
if ($LASTEXITCODE -ne 0) { Write-Warning 'The unapproved model was not deployed (quota or model). Note it in the evidence.' }
