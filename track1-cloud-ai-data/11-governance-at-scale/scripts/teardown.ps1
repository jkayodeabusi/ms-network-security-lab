# Removes everything the lab made and puts the subscription back under the root group.
[CmdletBinding(SupportsShouldProcess)] param()
. "$PSScriptRoot\common.ps1"
if (-not $PSCmdlet.ShouldProcess("$($Cfg.ResourceGroup) and the t111 management groups", 'delete')) { return }
$rg = $Cfg.ResourceGroup
$logs = Get-LabName 'Microsoft.OperationalInsights/workspaces'
if ($logs) { az lock delete -g $rg -n t111-keep-logs --resource $logs --resource-type Microsoft.OperationalInsights/workspaces 2>$null }
# Role assignments of the two policy identities
foreach ($a in 't111-tag', 't111-sqlaudit') {
    $who = az policy assignment show -n $a --scope $RgId --query identity.principalId -o tsv 2>$null
    if ($who) { az role assignment list --scope $RgId --query "[?principalId=='$who'].id" -o tsv | ForEach-Object { az role assignment delete --ids $_ } }
}
$ai = Get-LabName 'Microsoft.CognitiveServices/accounts'
$aiLoc = if ($ai) { az cognitiveservices account show -g $rg -n $ai --query location -o tsv }
if ((az group exists -n $rg) -eq 'true') { az group delete -n $rg --yes; Assert-Ok 'delete resource group' }
if ($ai) { az cognitiveservices account purge -g $rg -n $ai -l $aiLoc }
az policy assignment delete -n t111-audit --scope $Top 2>$null
az policy set-definition delete -n t111-guardrails --management-group $Cfg.TopGroup --yes 2>$null
az policy definition delete -n t111-model-names --management-group $Cfg.TopGroup --yes 2>$null
az policy definition delete -n t111-rg-needs-owner --management-group $Cfg.TopGroup --yes 2>$null
az account management-group subscription remove --name $Cfg.CorpGroup --subscription $Sub 2>$null
foreach ($g in $Cfg.CorpGroup, $Cfg.ZonesGroup, $Cfg.TopGroup) { az account management-group delete --name $g -o none }
Remove-Item "$State\exemption-end.txt" -ErrorAction SilentlyContinue
Write-Host "Left over (both should be empty):"
az group list --query "[?name=='$rg'].name" -o tsv
az account management-group entities list --query "[].name" -o tsv | Where-Object { $_ -like 't111*' }
