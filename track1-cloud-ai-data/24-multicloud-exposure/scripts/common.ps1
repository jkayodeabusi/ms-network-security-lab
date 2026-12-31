# T1-24 - shared helpers, dot-sourced by every script here. Azure CLI and AWS CLI only.
$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'   # run-time outputs (git-ignored)

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    foreach ($k in 'SubscriptionId', 'AwsWebProfile', 'AwsOtherProfile') {
        if ($cfg[$k] -like 'YOUR-*') { throw "config: set $k in scripts/config.local.psd1." }
    }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    # Names that must be globally unique come from the subscription ID.
    $sha = [Security.Cryptography.SHA256]::Create()
    $hex = -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($cfg.SubscriptionId))[0..3] | ForEach-Object { $_.ToString('x2') })
    $cfg.StorageName = "stt124$hex"
    $cfg.AiName = "ai-t124-$hex"
    return $cfg
}

# Optional lab-only AWS profiles (role assumption), so your own AWS config is left alone.
$awsConfig = Join-Path $script:StateDir 'aws-config'
if (Test-Path $awsConfig) { $env:AWS_CONFIG_FILE = $awsConfig }

# Runs a CLI and returns @{ Ok; Out; Err }. Warnings on stderr do not count as failure.
function Invoke-CliRaw {
    param([Parameter(Mandatory)][string] $Exe, [Parameter(Mandatory)][string[]] $CliArgs)
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $all = & $Exe @CliArgs 2>&1; $code = $LASTEXITCODE } finally { $ErrorActionPreference = $old }
    $out = @($all | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }) -join "`n"
    $err = @($all | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] } | ForEach-Object { $_.ToString() }) -join "`n"
    return @{ Ok = ($code -eq 0); Out = $out; Err = $err }
}
function Invoke-Az {
    param([Parameter(Mandatory)][string[]] $AzArgs)
    $r = Invoke-CliRaw az ($AzArgs + '--only-show-errors')
    if (-not $r.Ok) { throw "az $($AzArgs[0]) $($AzArgs[1]) failed: $($r.Err)" }
    return $r.Out
}
function Get-AzJson {
    param([Parameter(Mandatory)][string[]] $AzArgs)
    $t = Invoke-Az ($AzArgs + @('-o', 'json'))
    # Assign first: Windows PowerShell 5.1 would otherwise hand a JSON array back as one object.
    if ($t) { $o = $t | ConvertFrom-Json; return $o }
}
function Invoke-Aws {
    param($Config, [string] $AwsProfile, [Parameter(Mandatory)][string[]] $AwsArgs)
    $r = Invoke-CliRaw aws ($AwsArgs + @('--profile', $AwsProfile, '--region', $Config.AwsRegion, '--output', 'json'))
    if (-not $r.Ok) { throw "aws $($AwsArgs[0]) $($AwsArgs[1]) failed: $($r.Err)" }
    if ($r.Out) { $o = $r.Out | ConvertFrom-Json; return $o }
}
function Get-AwsAccountId { param($Config, [string] $AwsProfile) return (Invoke-Aws $Config $AwsProfile @('sts', 'get-caller-identity')).Account }

function Set-LabSubscription { param($Config) Invoke-Az @('account', 'set', '--subscription', $Config.SubscriptionId) | Out-Null }

$script:ConnectorApi = '2024-08-01-preview'
function Get-AwsConnectors {
    param($Config)
    $u = "https://management.azure.com/subscriptions/$($Config.SubscriptionId)/providers/Microsoft.Security/securityConnectors?api-version=$script:ConnectorApi"
    $r = Get-AzJson @('rest', '--method', 'get', '--url', $u)
    return @($r.value | Where-Object { $_.properties.environmentName -eq 'AWS' })
}

# Azure Resource Graph over plain REST, so no CLI extension is needed.
function Search-Graph {
    param($Config, [string] $Query)
    $file = Join-Path $script:StateDir 'graph-query.json'
    @{ subscriptions = @($Config.SubscriptionId); query = $Query } | ConvertTo-Json | Set-Content $file -Encoding ascii -WhatIf:$false
    $r = Get-AzJson @('rest', '--method', 'post', '--url', 'https://management.azure.com/providers/Microsoft.ResourceGraph/resources?api-version=2021-03-01', '--body', "@$file")
    return @($r.data | Where-Object { $_ })
}

function Get-StorageConnectionString {
    param($Config)
    return Invoke-Az @('storage', 'account', 'show-connection-string', '-g', $Config.WorkRg, '-n', $Config.StorageName, '--query', 'connectionString', '-o', 'tsv')
}
