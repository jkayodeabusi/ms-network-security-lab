<#
.SYNOPSIS
    T1·08 · deletes the lab's resource group (only if it carries the lab tag). Billing stops with it.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Invoke-Az account set --subscription $cfg.SubscriptionId | Out-Null
if (-not ((Invoke-Az group exists --name $cfg.ResourceGroup))) { Write-Host 'Nothing to delete.'; return }
$rg = Invoke-Az group show --name $cfg.ResourceGroup
if ($rg.tags.lab -ne 't108') { throw "$($cfg.ResourceGroup) is not tagged lab=t108, so it is not this lab's. Stopped." }
$apims = @(Invoke-Az resource list -g $cfg.ResourceGroup --resource-type Microsoft.ApiManagement/service)
if ($PSCmdlet.ShouldProcess($cfg.ResourceGroup, 'delete the resource group and everything in it')) {
    Invoke-Az group delete --name $cfg.ResourceGroup --yes | Out-Null
    foreach ($a in $apims) { Invoke-Az apim deletedservice purge --service-name $a.name --location $a.location | Out-Null }
    Write-Host "Group exists now: $(Invoke-Az group exists --name $cfg.ResourceGroup)"
    Remove-Item (Join-Path $script:StateDir 'outputs.json') -ErrorAction SilentlyContinue
}
