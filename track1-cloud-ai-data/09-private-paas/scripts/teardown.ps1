# T1·09 · Deletes everything the lab made: the resource group, then the soft-deleted vault.
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$rg = $cfg.ResourceGroup
if (-not $rg.StartsWith('rg-t109-')) { throw "Refusing to delete '$rg': the name doesn't start with rg-t109-." }
if (-not $PSCmdlet.ShouldProcess($rg, 'delete the resource group and purge its key vault')) { return }
$sub = Invoke-AzJson account show --query id
$ErrorActionPreference = 'Continue'
# The perimeter won't delete while resources are still associated with it.
foreach ($i in 0, 1) { az rest --method delete --url "https://management.azure.com/subscriptions/$sub/resourceGroups/$rg/providers/Microsoft.Network/networkSecurityPerimeters/nsp-t109/resourceAssociations/assoc-$($i)?api-version=2023-08-01-preview" --only-show-errors --output none 2>$null }
$vaults = @(Invoke-AzJson keyvault list --resource-group $rg --query '[].name')
# A vault a first, blocked run already deleted still needs purging.
$vaults += @(Invoke-AzJson keyvault list-deleted --query "[?starts_with(name,'kv-t109-')].name")
# Azure won't delete these with the group: the search service's shared link, then the hospital endpoint and the
# Private Link service it connects to.
foreach ($s in @(Invoke-AzJson resource list --resource-group $rg --resource-type Microsoft.Search/searchServices --query '[].name') | Where-Object { $_ }) {
    az search shared-private-link-resource delete --resource-group $rg --service-name $s --name spl-records --yes --only-show-errors --output none 2>$null
}
az network private-endpoint delete --resource-group $rg --name pe-hospital-score --only-show-errors --output none 2>$null
az network private-link-service delete --resource-group $rg --name pls-t109-score --only-show-errors --output none 2>$null
az group delete --name $rg --yes --only-show-errors
foreach ($v in $vaults | Where-Object { $_ }) { az keyvault purge --name $v --only-show-errors --output none }
Write-Host "Resource group still there: $(az group exists --name $rg)"
