# T1·13 · shared helpers, dot-sourced by every script in this folder. Azure CLI only.
$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'   # run-time outputs (git-ignored)

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.SubscriptionId -like 'YOUR-*') { throw 'config: set SubscriptionId in scripts/config.local.psd1 (test subscription).' }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

# Runs az and returns @{ Ok; Out }. Warnings on stderr do not count as failure.
function Invoke-AzRaw {
    param([Parameter(Mandatory)][string[]] $AzArgs)
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $all = & az @AzArgs --only-show-errors 2>&1; $code = $LASTEXITCODE } finally { $ErrorActionPreference = $old }
    $out = @($all | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }) -join "`n"
    $err = @($all | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] } | ForEach-Object { $_.ToString() }) -join "`n"
    return @{ Ok = ($code -eq 0); Out = $out; Err = $err }
}

function Invoke-Az {
    param([Parameter(Mandatory)][string[]] $AzArgs)
    $r = Invoke-AzRaw $AzArgs
    if (-not $r.Ok) { throw "az $($AzArgs[0..([Math]::Min(2,$AzArgs.Count-1))] -join ' ') failed: $($r.Err)" }
    return $r.Out
}

function Get-AzJson {
    param([Parameter(Mandatory)][string[]] $AzArgs)
    $t = Invoke-Az ($AzArgs + @('-o', 'json'))
    # Assign first: Windows PowerShell 5.1 would otherwise hand a JSON array back as one object.
    if ($t) { $o = $t | ConvertFrom-Json; return $o }
}

function Set-LabSubscription { param($Config) Invoke-Az @('account', 'set', '--subscription', $Config.SubscriptionId) | Out-Null }

function Get-LabVault {
    param($Config)
    $v = Get-AzJson @('backup', 'vault', 'list', '-g', $Config.WorkRg)
    if (-not $v) { throw "No vault in $($Config.WorkRg). Run deploy.ps1 first." }
    return @($v)[0]
}

function Get-ItemArgs {
    param($Config, $VaultName)
    return @('-g', $Config.WorkRg, '-v', $VaultName, '-c', 'vm-t113-files', '-i', 'vm-t113-files', '--backup-management-type', 'AzureIaasVM', '--workload-type', 'VM')
}

# 'az backup item show' names the item with -n; the other backup commands use -i.
function Get-ItemShowArgs {
    param($Config, $VaultName)
    return @(Get-ItemArgs $Config $VaultName | ForEach-Object { if ($_ -ceq '-i') { '-n' } else { $_ } })
}

function Get-GuardId {
    param($Config)
    return "/subscriptions/$($Config.SubscriptionId)/resourceGroups/$($Config.GuardRg)/providers/Microsoft.DataProtection/resourceGuards/guard-t113"
}
