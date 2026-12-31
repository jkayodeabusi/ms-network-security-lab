<# Force-deletes the workspace, the resource group and the test user. The playbook's identity and its
   Graph permission go with the playbook. #>
[CmdletBinding()]
param([switch]$WhatIf, [switch]$Yes)
. "$PSScriptRoot\common.ps1"
$rg = $Config.ResourceGroup
$upn = Get-TestUpn
if ($WhatIf) { Invoke-Az resource list -g $rg --query '[].{name:name,type:type}' -o table; "and the user $upn"; return }
if (-not $Yes -and (Read-Host "Type $rg to delete it") -ne $rg) { 'Cancelled.'; return }
& az monitor log-analytics workspace delete -g $rg -n $Config.Workspace --force true --yes
Invoke-Az group delete -n $rg --yes -o none
if (Invoke-Az ad user list --upn $upn --query '[].id' -o tsv) { Invoke-Az ad user delete --id $upn }
Remove-Item (Join-Path $StateDir 'outputs.json') -ErrorAction SilentlyContinue
"Deleted. Check: az group exists -n $rg"
