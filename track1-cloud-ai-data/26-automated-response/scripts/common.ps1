$ErrorActionPreference = 'Stop'
$Config = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'config.psd1')
$local = Join-Path $PSScriptRoot 'config.local.psd1'   # git-ignored overrides
if (Test-Path $local) { (Import-PowerShellDataFile $local).GetEnumerator() | ForEach-Object { $Config[$_.Key] = $_.Value } }
$StateDir = Join-Path $PSScriptRoot '..\state'
New-Item -ItemType Directory -Force $StateDir | Out-Null

function Invoke-Az {
    $out = & az @args
    if ($LASTEXITCODE -ne 0) { throw "az $($args -join ' ' -replace 'Password=\S+', 'Password=<hidden>') failed" }
    $out
}

function Get-LabOutputs {
    $file = Join-Path $StateDir 'outputs.json'
    if (-not (Test-Path $file)) { throw 'Run deploy.ps1 first.' }
    Get-Content $file -Raw | ConvertFrom-Json
}

# REST through az, with the body in a file so quoting survives Windows.
function Invoke-Rest([string]$Method, [string]$Url, $Body, [string]$Resource) {
    $a = @('rest', '--method', $Method, '--url', $Url, '-o', 'json')
    if ($Resource) { $a += '--resource', $Resource }
    if ($null -ne $Body) {
        $file = Join-Path $StateDir 'body.json'
        ConvertTo-Json -InputObject $Body -Depth 8 | Set-Content $file -Encoding ascii
        $a += '--body', "@$file"
    }
    $r = Invoke-Az @a
    if ($r) { $r | ConvertFrom-Json }
}

function Get-TestUpn {
    $domains = Invoke-Rest get 'https://graph.microsoft.com/v1.0/domains'
    "$($Config.TestUser)@$(($domains.value | Where-Object isDefault).id)"
}
