<# Step 2 · the gate. Copies files from uploads to ai-ingest only when the scan allows it.
   In production this is a function started by the scanner's Event Grid event; here you run it. #>
[CmdletBinding()]
param([switch]$WhatIf)
. "$PSScriptRoot\common.ps1"
$account = (Get-LabOutputs).storageAccount
$auth = @('--account-name', $account, '--auth-mode', 'login')

foreach ($name in (Invoke-Az storage blob list -c uploads @auth --query '[].name' -o tsv)) {
    $result = [string](Get-BlobTags $account uploads $name)[$Config.ScanResultTag]
    if (Test-PromoteAllowed $result $Config.RequireCleanScan) {
        if (-not $WhatIf) {
            Invoke-Az storage blob copy start @auth --destination-container ai-ingest --destination-blob $name `
                --source-uri "https://$account.blob.core.windows.net/uploads/$name" -o none
        }
        Write-Host "PROMOTED  $name  (scan: $(if ($result) { $result } else { 'none' }))"
    } else {
        Write-Host "HELD      $name  (scan: $(if ($result) { $result } else { 'none' }))"
    }
}
