<#
.SYNOPSIS
    T2·15 Steps 3 and 4 · which code runs where, and the same alerts in two orders. Reads only.
.DESCRIPTION
    Our own small version of code-to-cloud mapping: it works without a paid plan, and at once. Azure says what runs and what is on the
    internet. The label on each image says which repo it came from. GitHub says what is wrong with that repo.
#>
[CmdletBinding()]
param([switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg
Write-Step '3' 'What runs, and where it came from'
$running = @(Get-Running $cfg); Save-State $cfg 'running.json' $running
foreach ($a in $running) { Write-Host ("  {0,-20} {1,-10} holds: {2,-12} built from: {3} @ {4}" -f $a.app, $(if ($a.internet) { 'INTERNET' } else { 'inside' }), $a.holds, $(if ($a.repo) { $a.repo } else { 'UNKNOWN (no label)' }), "$($a.commit)".PadRight(7).Substring(0, 7)) }
Write-Step '4' 'The same alerts, in two orders'
$alerts = @(Get-Alerts $cfg); Save-State $cfg 'alerts.json' $alerts
$c = Join-Path $cfg.StateDir 'connected.json'; if (-not (Test-Path $c)) { '["*"]' | Set-Content $c -Encoding ASCII }
Invoke-Tool 'rank.mjs' @((Join-Path $cfg.StateDir 'alerts.json'), (Join-Path $cfg.StateDir 'running.json'), $c) | ForEach-Object { Write-Host $_ }
