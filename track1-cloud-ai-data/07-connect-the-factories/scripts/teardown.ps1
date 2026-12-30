<#
.SYNOPSIS
    T1·07 · Deletes the resource group (all the Azure cost) and, with EnablePrivateAccess, the Entra objects.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Invoke-Az account set --subscription $cfg.SubscriptionId | Out-Null
if ($cfg.EnablePrivateAccess) { & (Join-Path $PSScriptRoot 'private-access.ps1') -Remove -WhatIf:$WhatIfPreference }
if ((az group exists --name $cfg.ResourceGroup) -eq 'true' -and $PSCmdlet.ShouldProcess("resource group $($cfg.ResourceGroup)", 'delete')) {
    Invoke-Az group delete --name $cfg.ResourceGroup --yes
    Write-Host "Deleted. Read it back: az group exists --name $($cfg.ResourceGroup)  ->  false"
}
