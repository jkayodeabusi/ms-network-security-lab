<#
.SYNOPSIS
    T2·08 · deletes the deployment stack, and with it the resource group and everything billed, then reads back. The repo stays: it's free.
.DESCRIPTION
    Permanent, and asked for (or -Force). Only this lab's stack and tagged resource group are touched.
    Needs: Azure CLI, Owner on the subscription (deleting a stack with deny settings needs the deny permission, facts D5).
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
}
if (Invoke-Az @('stack', 'sub', 'show', '--name', $cfg.StackName) -AllowNotFound) {
    if (-not $PSCmdlet.ShouldProcess("$($cfg.StackName), $($cfg.ResourceGroup) and everything in it", 'DELETE (cannot be undone)')) { return }
    $null = Invoke-Az @('stack', 'sub', 'delete', '--name', $cfg.StackName, '--action-on-unmanage', 'deleteAll', '--yes')
    Write-Ok "deleted $($cfg.StackName) and what it managed"
} else { Write-Note "$($cfg.StackName) is already gone" }
if (-not $WhatIfPreference) {
    $left = Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup)
    Write-Host "`nRead back: stack exists = $($null -ne (Invoke-Az @('stack', 'sub', 'show', '--name', $cfg.StackName) -AllowNotFound)); resource group exists = $left"
    if ($left) { Write-Host 'The resource group is still there and may still cost money. Look inside it before you delete it.' -ForegroundColor Red }
    Write-Host 'The GitHub repo costs nothing, so it stays. The IDs in it point at an identity that no longer exists.'
}
