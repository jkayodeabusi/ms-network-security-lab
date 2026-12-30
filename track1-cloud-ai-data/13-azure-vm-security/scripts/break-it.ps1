# T1·13 · the break-it. A stolen "backup admin" (a short-lived service principal with Backup Contributor
# on the server's resource group and only Reader on the Resource Guard) tries to destroy the backups.
#   -Phase Setup    create the attacker          (needs: Owner, and may register applications)
#   -Phase Attack   try it with MUA ON           (expected: refused)
#   -Phase MuaOff   remove the one control       (the one-line change)
#   -Phase Attack   try it again                 (expected: protection stopped, points soft-deleted)
#   -Phase Restore  undelete, resume, re-protect
# The secret lives in memory and a temporary CLI profile for one run, and expires the next day.
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)][ValidateSet('Setup', 'Attack', 'MuaOff', 'Restore')][string] $Phase)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg
$vault = (Get-LabVault $cfg).name
$scope = "/subscriptions/$($cfg.SubscriptionId)/resourceGroups"

function Get-AttackerAppId { @(Get-AzJson @('ad', 'app', 'list', '--display-name', $cfg.AttackerName))[0].appId }

if ($Phase -eq 'Setup') {
    if (-not $PSCmdlet.ShouldProcess($cfg.AttackerName, 'create the test service principal and two role assignments')) { return }
    $app = Get-AttackerAppId
    if (-not $app) {
        $app = (Get-AzJson @('ad', 'app', 'create', '--display-name', $cfg.AttackerName)).appId
        Invoke-Az @('ad', 'sp', 'create', '--id', $app) | Out-Null
        Start-Sleep 30
    }
    foreach ($a in @(@('Backup Contributor', "$scope/$($cfg.WorkRg)"), @('Reader', "$scope/$($cfg.GuardRg)"))) {
        Invoke-Az @('role', 'assignment', 'create', '--assignee', $app, '--role', $a[0], '--scope', $a[1]) | Out-Null
    }
    'Attacker ready. Role changes can take a few minutes.'; return
}

if ($Phase -eq 'MuaOff') {
    if ($PSCmdlet.ShouldProcess($vault, 'REMOVE multi-user authorization')) {
        Invoke-Az @('backup', 'vault', 'resource-guard-mapping', 'delete', '-g', $cfg.WorkRg, '-n', $vault, '--yes') | Out-Null
        'MUA is off. That is the only change.'
    }
    return
}

if ($Phase -eq 'Restore') {
    if (-not $PSCmdlet.ShouldProcess($vault, 'undelete, resume protection, restore immutability and MUA')) { return }
    $item = Get-AzJson (@('backup', 'item', 'show') + (Get-ItemShowArgs $cfg $vault))
    if ($item.properties.isScheduledForDeferredDelete) { Invoke-Az (@('backup', 'protection', 'undelete') + (Get-ItemArgs $cfg $vault)) | Out-Null; Start-Sleep 60 }
    Invoke-Az (@('backup', 'protection', 'resume', '--policy-name', 'EnhancedPolicy') + (Get-ItemArgs $cfg $vault)) | Out-Null
    Invoke-Az @('backup', 'vault', 'update', '-g', $cfg.WorkRg, '-n', $vault, '--immutability-state', 'Unlocked') | Out-Null
    Invoke-Az @('backup', 'vault', 'resource-guard-mapping', 'update', '-g', $cfg.WorkRg, '-n', $vault, '--resource-guard-id', (Get-GuardId $cfg)) | Out-Null
    'Restored. Run verify.ps1.'; return
}

# -Phase Attack
if (-not $PSCmdlet.ShouldProcess($vault, 'run the attack as the test backup admin')) { return }
$app = Get-AttackerAppId
if (-not $app) { throw 'Run -Phase Setup first.' }
$tenant = Invoke-Az @('account', 'show', '--query', 'tenantId', '-o', 'tsv')
$secret = Invoke-Az @('ad', 'app', 'credential', 'reset', '--id', $app, '--end-date', (Get-Date).ToUniversalTime().AddDays(1).ToString('yyyy-MM-ddTHH:mm:ssZ'), '--query', 'password', '-o', 'tsv')
$mine = $env:AZURE_CONFIG_DIR
$temp = Join-Path ([IO.Path]::GetTempPath()) ('t113-' + [guid]::NewGuid().ToString('N'))
try {
    Start-Sleep 30
    $env:AZURE_CONFIG_DIR = $temp
    Invoke-Az @('login', '--service-principal', '-u', $app, "--password=$secret", '--tenant', $tenant, '-o', 'none') | Out-Null
    Set-LabSubscription $cfg
    $tries = @(
        @{ Name = 'turn immutability off';          Args = @('backup', 'vault', 'update', '-g', $cfg.WorkRg, '-n', $vault, '--immutability-state', 'Disabled', '-o', 'none') }
        @{ Name = 'stop backup and delete the data'; Args = @('backup', 'protection', 'disable', '--delete-backup-data', 'true', '--yes', '-o', 'none') + (Get-ItemArgs $cfg $vault) }
    )
    foreach ($t in $tries) {
        $r = Invoke-AzRaw $t.Args
        if ($r.Ok) { "ALLOWED  $($t.Name)" } else { "REFUSED  $($t.Name): $(($r.Err -split "`n")[0])" }
    }
}
finally {
    if ($temp -and (Test-Path $temp)) { Remove-Item $temp -Recurse -Force }
    $env:AZURE_CONFIG_DIR = $mine
    $secret = $null
}
