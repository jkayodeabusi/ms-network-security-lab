<#
.SYNOPSIS
    T2·14 Step 7 · one line in the configuration lets anybody close alerts. A helper bot closes them all, without a word.
.DESCRIPTION
    Open   : "code_scanning_delegated_alert_dismissal": "disabled". The helper runs in three repos. Zero open alerts, zero fixes.
    Restore: the line goes back, every alert the helper closed is opened again, and the helper runs once more. Now it is refused.
.EXAMPLE
    ./break-it.ps1 -Phase Open
    ./break-it.ps1 -Phase Restore
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Open', 'Restore')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $org = $cfg.Org
function Set-Dismissal([string] $Value) {
    $c = Get-Configuration $cfg 'brackenfold-2-scan'; if (-not $c) { throw 'Run scan.ps1 first.' }
    $null = Invoke-GhApi -Method PATCH -Path "orgs/$org/code-security/configurations/$($c.id)" -Body @{ code_scanning_delegated_alert_dismissal = $Value }
    Start-Sleep -Seconds 10
    $null = Wait-For -Minutes 5 -Every 5 -What 'the configuration to reach every repo' -Test { -not (Get-Attached $cfg | Where-Object { $_.status -in 'updating', 'attaching' }) }
    Write-Host "  code_scanning_delegated_alert_dismissal: $((Get-Configuration $cfg 'brackenfold-2-scan').code_scanning_delegated_alert_dismissal)"
}
function Show-Report([string] $Name) { $a = @(Get-Alerts $cfg); Save-State $cfg "alerts-$Name.json" $a; Invoke-Tool 'dismissed.mjs' @((Join-Path $cfg.StateDir "alerts-$Name.json")) | ForEach-Object { Write-Host "  $_" }; return }

Write-Step '7' "Break it: $Phase"
if ($Phase -eq 'Open') {
    if (Read-State $cfg 'break-it-Open.json') { throw 'Already open. Run -Phase Restore.' }
    $repos = @(Get-Alerts $cfg | Where-Object state -eq 'open' | ForEach-Object repo | Select-Object -Unique); if (-not $repos) { throw 'No open alerts left to close.' }
    if (-not $PSCmdlet.ShouldProcess(($repos -join ', '), 'let anybody dismiss alerts, and run the helper bot')) { return }
    Set-Dismissal 'disabled'; $lines = @(Start-Helper $cfg $repos); $lines | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    Show-Report 'open'
    Save-State $cfg 'break-it-Open.json' ([ordered]@{ ran = (Get-Date).ToString('o'); repos = $repos; helper = $lines })
    Write-Host "`nNow restore it: ./break-it.ps1 -Phase Restore" -ForegroundColor Yellow; return
}
$o = Read-State $cfg 'break-it-Open.json'; if (-not $o) { throw 'Nothing to restore. Run -Phase Open first.' }
if (-not $PSCmdlet.ShouldProcess(($o.repos -join ', '), 'put the line back, open the alerts again, run the helper once more')) { return }
Set-Dismissal 'enabled'
$again = @(Get-Alerts $cfg | Where-Object { $_.state -eq 'dismissed' -and -not $_.comment -and $_.dismissed_by -like '*bot*' })
foreach ($a in $again) { $null = Invoke-GhApi -Method PATCH -Path "repos/$org/$($a.repo)/code-scanning/alerts/$($a.number)" -Body @{ state = 'open' } }
Write-Ok "$($again.Count) alerts are open again"
$lines = @(Start-Helper $cfg @($o.repos)); $lines | ForEach-Object { Write-Host "  $_" }
Show-Report 'restored'
Save-State $cfg 'break-it-Restore.json' ([ordered]@{ ran = (Get-Date).ToString('o'); reopened = $again.Count; helper = $lines })
if ($lines -match ': closed$') { throw 'The helper still closed an alert. Read the configuration in Settings before you go on.' }
Write-Ok 'the helper was refused, and the alerts are still there'
