<#
.SYNOPSIS
    T1·06 · Removes everything the lab built. Asks first.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (-not $PSCmdlet.ShouldProcess($cfg.ResourceGroup, 'delete the whole lab')) { return }
if ((az group exists --name $cfg.ResourceGroup) -eq 'true') {
    # A committed configuration blocks deleting the network manager, so take both away first.
    if (Invoke-Az resource list --resource-group $cfg.ResourceGroup --resource-type Microsoft.Network/networkManagers) {
        foreach ($t in 'SecurityAdmin', 'Connectivity') {
            try { Publish-AvnmConfig $cfg $t @() } catch { Write-Warning $_ }
        }
    }
    az network watcher flow-log delete --location $cfg.Location --name "fl-$($cfg.Prefix)-app01" --only-show-errors 2>$null
    Write-Host '  deleting the resource group (several minutes)...'
    az group delete --name $cfg.ResourceGroup --yes --only-show-errors
}
if ((az group exists --name $cfg.ResourceGroup) -eq 'true') { Write-Warning 'The resource group is still there. Something is still billing: run this again.' }
else { Write-Host 'Gone. NetworkWatcherRG is Azure''s own and stays.' }
Remove-Item (Join-Path $script:StateDir 'labkey*') -ErrorAction SilentlyContinue
