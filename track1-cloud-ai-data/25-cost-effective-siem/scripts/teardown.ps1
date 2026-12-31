<# Removes the Activity log setting, force-deletes the workspace (no 14-day soft delete) and the resource group.
   If you connected the workspace to the Defender portal, disconnect it there FIRST. #>
[CmdletBinding()]
param([switch]$WhatIf, [switch]$Yes)
. "$PSScriptRoot\common.ps1"
$rg = $Config.ResourceGroup
if ($WhatIf) { Invoke-Az resource list -g $rg --query '[].{name:name,type:type}' -o table; return }
if (-not $Yes -and (Read-Host "Type $rg to delete it") -ne $rg) { 'Cancelled.'; return }
& az monitor diagnostic-settings subscription delete -n t125-activity --yes
& az monitor log-analytics workspace delete -g $rg -n $Config.Workspace --force true --yes
Invoke-Az group delete -n $rg --yes -o none
Remove-Item (Join-Path $StateDir 'outputs.json') -ErrorAction SilentlyContinue
'Deleted. Check: az group exists -n ' + $rg
