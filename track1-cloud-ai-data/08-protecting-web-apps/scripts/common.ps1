# T1·08 · shared helpers, dot-sourced by every script in this folder.
$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'        # run-time outputs (git-ignored)
$script:BrowserUA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36'

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.SubscriptionId -like 'YOUR-*') { throw 'config: set SubscriptionId in config.local.psd1 (a test subscription).' }
    if ($cfg.EnableApi -and $cfg.PublisherEmail -like 'YOUR-*') { throw 'config: EnableApi needs PublisherEmail in config.local.psd1.' }
    if ($cfg.EnableDdosIp -and -not $cfg.EnablePortal) { throw 'config: EnableDdosIp protects the gateway public IP, so it needs EnablePortal.' }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir | Out-Null }
    return $cfg
}

function Invoke-Az {
    # Runs az, returns parsed JSON, and stops on an error instead of carrying on with nothing.
    $out = & az @args --only-show-errors -o json
    if ($LASTEXITCODE -ne 0) { throw "az $($args -join ' ') failed (exit $LASTEXITCODE)." }
    if ($out) { return ($out -join "`n") | ConvertFrom-Json }
}

function Get-LabOutputs {
    $file = Join-Path $script:StateDir 'outputs.json'
    if (-not (Test-Path $file)) { throw 'Run deploy.ps1 first: state/outputs.json is missing.' }
    return Get-Content $file -Raw | ConvertFrom-Json
}

function Get-HttpCode {
    # One request. Returns the status code, or 0 if nothing answered.
    param([Parameter(Mandatory)] [string] $Url, [string] $Method = 'GET', [string] $UserAgent = $script:BrowserUA,
          [string[]] $Header = @(), [switch] $SkipCertificateCheck)
    $a = @('-s', '-o', 'NUL', '-w', '%{http_code}', '--max-time', '30', '-A', $UserAgent)
    if ($Method -eq 'HEAD') { $a += '-I' } elseif ($Method -ne 'GET') { $a += @('-X', $Method, '-d', 'user=test&password=test') }
    foreach ($h in $Header) { $a += @('-H', $h) }
    if ($SkipCertificateCheck) { $a += '-k' }
    return [int](& curl.exe @a $Url)
}

function ConvertTo-Base64Url { param([byte[]] $Bytes) [Convert]::ToBase64String($Bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_') }

function New-LabToken {
    # A lab-only HS256 token for API Management's validate-jwt. The key stays in state/ (git-ignored).
    param([Parameter(Mandatory)] [string] $Subject)
    $key = [Convert]::FromBase64String((Get-Content (Join-Path $script:StateDir 'jwt-key.txt') -Raw).Trim())
    $exp = [DateTimeOffset]::UtcNow.AddMinutes(30).ToUnixTimeSeconds()
    $enc = [Text.Encoding]::UTF8
    $head = ConvertTo-Base64Url $enc.GetBytes('{"alg":"HS256","typ":"JWT"}')
    $body = ConvertTo-Base64Url $enc.GetBytes("{`"sub`":`"$Subject`",`"aud`":`"t108-catalogue`",`"iss`":`"t108-lab`",`"exp`":$exp}")
    $hmac = New-Object Security.Cryptography.HMACSHA256 -ArgumentList (, $key)
    $sig = ConvertTo-Base64Url $hmac.ComputeHash($enc.GetBytes("$head.$body"))
    return "$head.$body.$sig"
}

function Write-Step { param($Number, $Title) Write-Host "`nStep $Number · $Title" -ForegroundColor Cyan }
