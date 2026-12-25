<#
.SYNOPSIS
    T2·19 · deletes what costs money per hour, then reads back. -KeepData: only the plan, the apps and the alert rule go; the traces stay for 30 days.
.DESCRIPTION
    Permanent, and asked for. Only this lab's tagged resource group is touched. The repo is free and stays.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $KeepData)
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot; $null = Assert-AzLab -Config $cfg
if (-not (Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup))) { Write-Note "$($cfg.ResourceGroup) is already gone"; return }
$g = Invoke-Az @('group', 'show', '-n', $cfg.ResourceGroup); if ($g.tags.lab -ne $cfg.Topic) { throw "$($cfg.ResourceGroup) doesn't carry the lab tag. Nothing was deleted." }
if ($KeepData) {
    if (-not $PSCmdlet.ShouldProcess("$($cfg.ResourceGroup): the plan, three apps, two identities, the alert rule", 'DELETE (cannot be undone)')) { return }
    $all = @(Invoke-Az @('resource', 'list', '-g', $cfg.ResourceGroup))
    foreach ($t in 'Microsoft.App/agents', 'Microsoft.Web/sites', 'Microsoft.Web/serverFarms', 'Microsoft.ManagedIdentity/userAssignedIdentities', 'Microsoft.Insights/scheduledQueryRules') { $ids = @($all | Where-Object { $_.type -eq $t } | ForEach-Object id); if ($ids.Count) { $null = Invoke-Az (@('resource', 'delete', '--ids') + $ids) } }
    Write-Host "`
Left in $($cfg.ResourceGroup):"; Invoke-Az @('resource', 'list', '-g', $cfg.ResourceGroup) | ForEach-Object { $_ } | ForEach-Object { Write-Host "  $($_.type)" }
} else {
    if (-not $PSCmdlet.ShouldProcess("$($cfg.ResourceGroup) and everything in it", 'DELETE (cannot be undone)')) { return }
    $null = Invoke-Az @('group', 'delete', '-n', $cfg.ResourceGroup, '--yes')
    Write-Host "Read back: resource group exists = $(Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup))"
}
