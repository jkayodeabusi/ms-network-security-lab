<# Break it · turns on-upload malware scanning Off or On for the lab's storage account. #>
[CmdletBinding()]
param([Parameter(Mandatory)][ValidateSet('On','Off')][string]$State)
. "$PSScriptRoot\common.ps1"
$id = Invoke-Az storage account show -g $Config.ResourceGroup -n (Get-LabOutputs).storageAccount --query id -o tsv
$body = @{ properties = @{
    isEnabled = $true; overrideSubscriptionLevelSettings = $true
    malwareScanning = @{ onUpload = @{ isEnabled = ($State -eq 'On'); capGBPerMonth = $Config.MalwareCapGb } }
    sensitiveDataDiscovery = @{ isEnabled = $true }
} } | ConvertTo-Json -Depth 6
$file = Join-Path $StateDir 'defender-body.json'
Set-Content $file $body -Encoding ascii
$url = "https://management.azure.com$id/providers/Microsoft.Security/defenderForStorageSettings/current?api-version=2025-06-01"
$r = Invoke-Az rest --method put --url $url --body "@$file" -o json | ConvertFrom-Json
"Malware scanning on upload: $($r.properties.malwareScanning.onUpload.isEnabled)"
