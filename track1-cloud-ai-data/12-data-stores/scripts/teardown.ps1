<# Deletes the lab's resource group and puts the Key Vault plan back.
   The vault has purge protection: its name stays soft-deleted for 7 days. #>
[CmdletBinding()]
param([switch]$WhatIf, [switch]$Yes)
. "$PSScriptRoot\common.ps1"
$rg = $Config.ResourceGroup
if ($WhatIf) { Invoke-Az resource list -g $rg --query '[].{name:name,type:type}' -o table; return }

if (-not $Yes -and (Read-Host "Type $rg to delete it") -ne $rg) { 'Cancelled.'; return }
$before = Join-Path $StateDir 'kv-plan-before.txt'
if (Test-Path $before) {
    Invoke-Az security pricing create -n KeyVaults --tier (Get-Content $before -TotalCount 1) -o none
    Remove-Item $before
}
# The immutability policy is unlocked; remove it so the invoice blobs can be deleted.
$o = Get-LabOutputs
$etag = Invoke-Az storage container immutability-policy show -g $rg --account-name $o.storageAccount -c invoices --query etag -o tsv
Invoke-Az storage container immutability-policy delete -g $rg --account-name $o.storageAccount -c invoices --if-match $etag -o none
Invoke-Az group delete -n $rg --yes -o none
foreach ($f in 'suffix.txt', 'outputs.json') { Remove-Item (Join-Path $StateDir $f) -ErrorAction SilentlyContinue }
'Deleted.'
