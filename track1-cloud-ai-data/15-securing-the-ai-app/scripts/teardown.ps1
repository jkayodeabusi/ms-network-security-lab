<#
.SYNOPSIS
    T1-15: deletes the resource group, purges the two soft-deleted services and puts Defender back.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (-not $PSCmdlet.ShouldProcess("$($cfg.ResourceGroup), its API Management and AI account", 'delete for good')) { return }

$record = Join-Path $script:StateDir 'defender-ai-before.txt'
if (Test-Path $record) {
    $was = (Get-Content -Path $record -TotalCount 1).Trim()
    Invoke-Az @('security', 'pricing', 'create', '--name', 'AI', '--tier', $was) | Out-Null
    Write-Host "Defender for AI Services put back to $was."
    Remove-Item -Path $record
}
if ((az group exists --name $cfg.ResourceGroup) -ne 'true') { Write-Host 'Nothing to delete.'; return }
$lab = Get-LabOutputs -Config $cfg
Invoke-Az @('group', 'delete', '--name', $cfg.ResourceGroup, '--yes') | Out-Null
# Both services are soft deleted. Purge them so the names and the model quota come back.
Invoke-Az @('apim', 'deletedservice', 'purge', '--service-name', $lab.Apim, '--location', $cfg.Location) | Out-Null
Invoke-Az @('cognitiveservices', 'account', 'purge', '--name', $lab.Account, '--resource-group', $cfg.ResourceGroup, '--location', $cfg.Location) | Out-Null
Write-Host 'Teardown finished.'
