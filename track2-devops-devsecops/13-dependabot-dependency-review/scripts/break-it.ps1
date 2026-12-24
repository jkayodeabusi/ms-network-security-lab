<#
.SYNOPSIS
    T2·13 Step 7 · one line in the gate's rules, "warn-only: true" (Open), then the same package against the right rules (Restore).
.DESCRIPTION
    Open   : the ruleset stays on and the check stays required. The line makes the check green, whatever it finds. The package with the critical hole is merged.
    Restore: takes the line and the package out, and offers the same pull request. This time it's refused.
.EXAMPLE
    ./break-it.ps1 -Phase Open
    ./break-it.ps1 -Phase Restore
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Open', 'Restore')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $repo = $cfg.Full
if (-not (Read-State $cfg 'newcomers.json')) { throw 'Run gate.ps1 first.' }
$title = 'Route rules: add jsonpath-plus (suggested by the assistant)'

Write-Step '7' "Break it: $Phase"
if ($Phase -eq 'Open') {
    if (Read-State $cfg 'break-it-Open.json') { throw 'Already open. Run -Phase Restore.' }
    if (-not $PSCmdlet.ShouldProcess($repo, 'set warn-only: true and merge a package with a critical hole (it is never installed)')) { return }
    $quiet = Send-Change $cfg 'quiet' @('warn-only') 'Make the dependency check less noisy, just for this week'
    if (-not $quiet.merged) { throw "The one-line change was refused: $($quiet.answer)" }
    Write-Warning 'warn-only: true is on main'
    $r = Send-Change $cfg 'route-rules' @('agent') $title; $r['gate'] = (Get-GateConfig $cfg) -match '(?m)^warn-only: true'
    Save-State $cfg 'break-it-Open.json' $r
    Write-Host "  check: $($r.review) · merged: $($r.merged)" -ForegroundColor Red
    Write-Host "`nNow restore it: ./break-it.ps1 -Phase Restore" -ForegroundColor Yellow
    return
}
if (-not (Read-State $cfg 'break-it-Open.json')) { throw 'Nothing to restore. Run -Phase Open first.' }
if (-not $PSCmdlet.ShouldProcess($repo, 'take warn-only and the package out again, then try the same pull request')) { return }
if ((Get-GateConfig $cfg) -match '(?m)^warn-only: true') {
    # src/rules.js stays: without its package it's a dead file, and the lab never runs it
    $back = Send-Change $cfg 'back' @('update', 'exceptions') 'Block again, and take jsonpath-plus out'
    if (-not $back.merged) { throw "The repair was refused: $($back.answer)" }
}
Write-Ok 'the check blocks again, and the package is out'
$r = Send-Change $cfg 'route-rules' @('agent') $title -Close
if ($r.merged) { throw 'It was merged again. Read .github/dependency-review.yml on main before you go on.' }
Save-State $cfg 'break-it-Restore.json' $r; Write-Ok "same package: refused. $($r.answer)"
