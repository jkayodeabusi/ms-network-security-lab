$ErrorActionPreference = 'Stop'
$Config = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'config.psd1')
$local = Join-Path $PSScriptRoot 'config.local.psd1'   # git-ignored overrides
if (Test-Path $local) { (Import-PowerShellDataFile $local).GetEnumerator() | ForEach-Object { $Config[$_.Key] = $_.Value } }
$StateDir = Join-Path $PSScriptRoot '..\state'
New-Item -ItemType Directory -Force $StateDir | Out-Null

function Invoke-Az {
    $out = & az @args
    if ($LASTEXITCODE -ne 0) { throw "az $($args -join ' ') failed" }
    $out
}

function Get-LabOutputs {
    $file = Join-Path $StateDir 'outputs.json'
    if (-not (Test-Path $file)) { throw 'Run deploy.ps1 first.' }
    Get-Content $file -Raw | ConvertFrom-Json
}

# Blob index tags through the REST API (the CLI command needs a preview extension).
function Get-BlobTags([string]$Account, [string]$Container, [string]$Name) {
    $token = Invoke-Az account get-access-token --resource https://storage.azure.com/ --query accessToken -o tsv
    $raw = Invoke-WebRequest -UseBasicParsing -Uri "https://$Account.blob.core.windows.net/$Container/$($Name)?comp=tags" `
        -Headers @{ Authorization = "Bearer $token"; 'x-ms-version' = '2023-11-03' }
    $xml = [xml]($raw.Content -replace '^[^<]+')
    $tags = @{}
    foreach ($t in @($xml.Tags.TagSet.Tag)) { if ($t) { $tags[$t.Key] = $t.Value } }
    $tags
}

# The gate, kept pure so it can be tested offline.
# Strict: only a clean verdict passes. Relaxed: anything not marked Malicious passes, including never scanned.
function Test-PromoteAllowed {
    param([string]$ScanResult, [bool]$RequireCleanScan = $true)
    if ($RequireCleanScan) { return $ScanResult -ceq 'No threats found' }
    return $ScanResult -cne 'Malicious'
}
