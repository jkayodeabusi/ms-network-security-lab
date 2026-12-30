# T1·13 · removes everything the lab created. -WhatIf previews. Needs: Owner on the test subscription.
# Deleted backup data and the vault stay soft-deleted (free) for 14 days, then go.
[CmdletBinding(SupportsShouldProcess)] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg
$has = (Invoke-Az @('group', 'exists', '-n', $cfg.WorkRg)) -eq 'true'
if ($has) {
    $v = @(Get-AzJson @('backup', 'vault', 'list', '-g', $cfg.WorkRg))[0]
    if ($v -and $PSCmdlet.ShouldProcess($v.name, 'remove MUA, immutability, backups and the vault')) {
        $map = Invoke-AzRaw @('backup', 'vault', 'resource-guard-mapping', 'show', '-g', $cfg.WorkRg, '-n', $v.name)
        if ($map.Ok -and $map.Out -match 'guard-t113') { Invoke-Az @('backup', 'vault', 'resource-guard-mapping', 'delete', '-g', $cfg.WorkRg, '-n', $v.name, '--yes') | Out-Null }
        Invoke-Az @('backup', 'vault', 'update', '-g', $cfg.WorkRg, '-n', $v.name, '--immutability-state', 'Disabled') | Out-Null
        $item = Invoke-AzRaw (@('backup', 'item', 'show') + (Get-ItemShowArgs $cfg $v.name) + @('-o', 'json'))
        if ($item.Ok -and -not ($item.Out | ConvertFrom-Json).properties.isScheduledForDeferredDelete) {
            Invoke-Az (@('backup', 'protection', 'disable', '--delete-backup-data', 'true', '--yes') + (Get-ItemArgs $cfg $v.name)) | Out-Null
        }
        Invoke-Az @('backup', 'vault', 'delete', '-g', $cfg.WorkRg, '-n', $v.name, '--yes') | Out-Null
    }
}
foreach ($g in $cfg.WorkRg, $cfg.GuardRg) {
    if ((Invoke-Az @('group', 'exists', '-n', $g)) -eq 'true' -and $PSCmdlet.ShouldProcess($g, 'delete resource group')) { Invoke-Az @('group', 'delete', '-n', $g, '--yes') | Out-Null }
}
# Azure Backup keeps the server's snapshots in its own group, which the steps above do not remove.
foreach ($g in @(Get-AzJson @('group', 'list') | ForEach-Object { $_.name } | Where-Object { $_ -like "AzureBackupRG_$($cfg.Location)_*" })) {
    foreach ($c in @(Get-AzJson @('resource', 'list', '-g', $g) | Where-Object { $_.name -like 'AzureBackup_vm-t113-files_*' })) {
        if ($PSCmdlet.ShouldProcess($c.name, 'delete the backup snapshot collection')) { Invoke-Az @('resource', 'delete', '--ids', $c.id) | Out-Null }
    }
    $left = Get-AzJson @('resource', 'list', '-g', $g)
    if (-not @($left | Where-Object { $_ }).Count -and $PSCmdlet.ShouldProcess($g, 'delete the empty backup group')) { Invoke-Az @('group', 'delete', '-n', $g, '--yes') | Out-Null }
}
foreach ($app in @(Get-AzJson @('ad', 'app', 'list', '--display-name', $cfg.AttackerName))) {
    if ($app -and $PSCmdlet.ShouldProcess($cfg.AttackerName, 'delete the test service principal')) { Invoke-Az @('ad', 'app', 'delete', '--id', $app.appId) | Out-Null }
}
$file = Join-Path $script:StateDir 'defender-before.json'
if ((Test-Path $file) -and $PSCmdlet.ShouldProcess('subscription', 'put Defender for Servers back')) {
    $before = Get-Content $file -Raw | ConvertFrom-Json
    $a = @('security', 'pricing', 'create', '-n', 'VirtualMachines', '--tier', $before.tier)
    if ($before.subPlan) { $a += @('--subplan', $before.subPlan) }
    Invoke-Az $a | Out-Null
    Remove-Item $file
}
'Read back:'
Get-AzJson @('group', 'list') | ForEach-Object { $_.name } | Where-Object { $_ -like 'rg-t113*' -or $_ -like 'AzureBackupRG_*' }
"Defender for Servers: $(Invoke-Az @('security','pricing','show','-n','VirtualMachines','--query','pricingTier','-o','tsv'))"
