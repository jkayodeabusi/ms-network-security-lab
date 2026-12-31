<#
.SYNOPSIS
    T1·09 · The break-it. Unlink: the private endpoint still exists, but the network can no longer read its DNS zone.
    -ReopenStorage also undoes the other two locks on storage (public access and the perimeter), so the app
    "works" over the public path and nobody notices. Restore with .\deploy.ps1.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $ReopenStorage)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$names = Get-LabNames -Config $cfg
if ($PSCmdlet.ShouldProcess('privatelink.blob.core.windows.net / link-company', 'delete the VNet link')) {
    az network private-dns link vnet delete --resource-group $cfg.ResourceGroup --zone-name privatelink.blob.core.windows.net --name link-company --yes --only-show-errors
}
if ($ReopenStorage -and $PSCmdlet.ShouldProcess($names.Storage, 'turn public network access back on and leave the perimeter')) {
    $sub = Invoke-AzJson account show --query id
    az rest --method delete --url "https://management.azure.com/subscriptions/$sub/resourceGroups/$($cfg.ResourceGroup)/providers/Microsoft.Network/networkSecurityPerimeters/nsp-t109/resourceAssociations/assoc-0?api-version=2023-08-01-preview" --only-show-errors --output none
    az storage account update --resource-group $cfg.ResourceGroup --name $names.Storage --public-network-access Enabled --default-action Allow --only-show-errors --output none
}
Write-Host 'Broken. Wait a minute, run .\proof.ps1, then put it back with .\deploy.ps1'
