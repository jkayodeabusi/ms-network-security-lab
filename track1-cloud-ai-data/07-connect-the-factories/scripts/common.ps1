# T1·07 · shared helpers, dot-sourced by every script in this folder.
$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'   # run-time outputs (git-ignored)

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.SubscriptionId -like 'YOUR-*') { throw 'config: set SubscriptionId in config.local.psd1 (a test subscription).' }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

function Invoke-Az {
    # Runs az and stops on failure. Never pass a secret here: arguments can end up in logs.
    param([Parameter(Mandatory, ValueFromRemainingArguments)] [string[]] $Arguments)
    $out = & az @Arguments --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw "az $($Arguments[0..2] -join ' ') failed." }
    return $out
}

function Get-AzJson { param([Parameter(Mandatory, ValueFromRemainingArguments)] [string[]] $Arguments)
    $out = Invoke-Az @Arguments --output json
    # Windows PowerShell 5.1 passes a JSON list on as ONE object. Store it first, so it comes out item by item.
    if ($out) { $parsed = ($out -join "`n") | ConvertFrom-Json; return $parsed }
}

function New-RandomSecret {
    # Never written to the screen or to the repo.
    $bytes = New-Object byte[] 30
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create(); $rng.GetBytes($bytes); $rng.Dispose()
    return ([Convert]::ToBase64String($bytes) -replace '[+/=]', 'x') + 'aA1!'
}

function Invoke-OnLine {
    # Runs one shell command on the plant's line VM and returns what it printed.
    param([Parameter(Mandatory)] $Config, [Parameter(Mandatory)] [string] $Command)
    $r = Get-AzJson vm run-command invoke --resource-group $Config.ResourceGroup --name vm-t107-line --command-id RunShellScript --scripts $Command
    return ($r.value[0].message -split "`n" | Where-Object { $_ -and $_ -notmatch '^(Enable succeeded|\[stdout\]|\[stderr\])' })
}

function Write-Step { param([int] $N, [string] $Text) Write-Host ("`n# Step {0} · {1}" -f $N, $Text) -ForegroundColor Cyan }
