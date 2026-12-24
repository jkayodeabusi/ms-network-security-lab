<#
.SYNOPSIS
    T2·07 · deletes the Azure resource group and purges the two lab vaults, then reads back. The repos stay: they're free.
.DESCRIPTION
    Both deletes are permanent and asked for (or -Force). Only a resource group with this lab's tag is touched, and only
    vaults that were inside it. Needs: Azure CLI, Owner or Contributor on the subscription.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $Force)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
$null = Assert-AzLab -Config $cfg
if ($Force) { $ConfirmPreference = 'None' }

if (Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup)) {
    $g = Invoke-Az @('group', 'show', '-n', $cfg.ResourceGroup)
    if ($g.tags.lab -ne $cfg.Topic) { throw "$($cfg.ResourceGroup) doesn't carry the lab tag. Nothing was deleted." }
    if (-not $PSCmdlet.ShouldProcess("$($cfg.ResourceGroup) and everything in it", 'DELETE resource group (cannot be undone)')) { return }
    $null = Invoke-Az @('group', 'delete', '-n', $cfg.ResourceGroup, '--yes')
    Write-Ok "deleted $($cfg.ResourceGroup)"
} else { Write-Note "$($cfg.ResourceGroup) is already gone" }

$inGroup = "/resourceGroups/$($cfg.ResourceGroup)/"
function Get-DeletedLabVault { @(Invoke-Az @('keyvault', 'list-deleted', '--resource-type', 'vault') | Where-Object { $_ -and $_.name -like 'kv-t207-*' -and $_.properties.vaultId -like "*$inGroup*" }) }
foreach ($v in Get-DeletedLabVault) {
    if ($PSCmdlet.ShouldProcess($v.name, 'PURGE deleted vault (cannot be undone)')) { $null = Invoke-Az @('keyvault', 'purge', '-n', $v.name); Write-Ok "purged $($v.name)" }
}
if (-not $WhatIfPreference) {
    Write-Host "`nRead back: resource group exists = $(Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup)); deleted lab vaults left = $(@(Get-DeletedLabVault).Count)"
    Write-Host 'The two GitHub repos cost nothing, so they stay. The IDs in them point at an identity that no longer exists.'
}
