<# A seller uploads two "product images" to the uploads container.
   -UseEicar replaces the second with Microsoft's harmless antivirus TEST string. Ask before using it.
   The content is sent from memory, so nothing lands on this PC's disk. #>
[CmdletBinding()]
param([switch]$UseEicar)
. "$PSScriptRoot\common.ps1"
$account = (Get-LabOutputs).storageAccount
$token = Invoke-Az account get-access-token --resource https://storage.azure.com/ --query accessToken -o tsv

function Send-Blob([string]$Name, [string]$Text) {
    Invoke-RestMethod -Method Put -Uri "https://$account.blob.core.windows.net/uploads/$Name" `
        -Headers @{ Authorization = "Bearer $token"; 'x-ms-version' = '2023-11-03'; 'x-ms-blob-type' = 'BlockBlob' } `
        -ContentType 'application/octet-stream' -Body ([Text.Encoding]::ASCII.GetBytes($Text)) | Out-Null
    Write-Host "uploaded uploads/$Name"
}

$run = Get-Date -Format 'HHmmss'
Send-Blob "mug-$run.png" 'harmless placeholder for a product photo'
if ($UseEicar) {
    # Split so this script file is not itself flagged; the value is the standard EICAR test string.
    $eicar = 'X5O!P%@AP[4\PZX54(P^)7CC)7}$' + 'EICAR-STANDARD-ANTIVIRUS-TEST-FILE!' + '$H+H*'
    Send-Blob "lamp-$run.png" $eicar
} else {
    Send-Blob "lamp-$run.png" 'second harmless placeholder'
}
