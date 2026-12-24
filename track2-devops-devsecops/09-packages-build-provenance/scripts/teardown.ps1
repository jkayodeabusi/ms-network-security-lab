<#
.SYNOPSIS
    T2·09 · takes the build identity out of Azure DevOps and deletes its resource group. The feed and the repos stay: they're free.
.DESCRIPTION
    Nothing in this lab is billed by the hour. This removes an identity (and the Basic seat it uses) that nobody needs any more.
    Permanent, and asked for (or -Force).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $Force)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
$null = Assert-AzLab -Config $cfg; Assert-AdoLab -Config $cfg
if ($Force) { $ConfirmPreference = 'None' }
$f = Join-Path $cfg.StateDir 'identity.json'
if ((Test-Path $f) -and $PSCmdlet.ShouldProcess('id-t209-build', 'remove from the Azure DevOps organization')) {
    $null = Invoke-Ado "https://vsaex.dev.azure.com/$($cfg.AdoOrg)/_apis/serviceprincipalentitlements/$((Get-Content $f -Raw | ConvertFrom-Json).entitlementId)?api-version=7.1-preview.1" -Method delete -AllowNotFound
    Remove-Item $f; Write-Ok 'removed from Azure DevOps'
}
if (Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup)) {
    if ((Invoke-Az @('group', 'show', '-n', $cfg.ResourceGroup)).tags.lab -ne $cfg.Topic) { throw "$($cfg.ResourceGroup) doesn't carry the lab tag. Nothing was deleted." }
    if ($PSCmdlet.ShouldProcess($cfg.ResourceGroup, 'DELETE the resource group (cannot be undone)')) { $null = Invoke-Az @('group', 'delete', '-n', $cfg.ResourceGroup, '--yes'); Write-Ok "deleted $($cfg.ResourceGroup)" }
}
if (-not $WhatIfPreference) { Write-Host "`nRead back: resource group exists = $(Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup)). The feed and both repos are still there and free." }
