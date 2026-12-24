<#
.SYNOPSIS
    T2·12 Steps 3 and 4 · ask Copilot Autofix for a fix, put it next to two fixes that look right, and let two tests decide.
.DESCRIPTION
    Propose: Autofix writes a fix for the js/sql-injection alert. We open it as a pull request, add the two missing tests, and do the same for
             two fixes WE wrote badly on purpose. Every branch gets a full scan and the tests. Nothing is merged.
    Merge  : after you have read the diff. Merges one fix, only if its tests pass and the alert is gone. Closes the others.
.EXAMPLE
    ./fixes.ps1 -Phase Propose
    ./fixes.ps1 -Phase Merge -Fix autofix
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Propose', 'Merge')] [string] $Phase, [ValidateSet('autofix', 'parameter')] [string] $Fix = 'autofix', [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $repo = $cfg.Full

if ($Phase -eq 'Propose') {
    $alert = @(Get-OpenAlerts $cfg | Where-Object { $_.rule.id -eq 'js/sql-injection' })[0]
    if (-not $alert) { throw 'No open js/sql-injection alert on main.' }
    if (-not $PSCmdlet.ShouldProcess($repo, "ask Copilot Autofix about alert $($alert.number), open three or four pull requests")) { return }
    $stamp = (Get-Date).ToString('MMddHHmm'); $made = @()

    Write-Step '3' "Copilot Autofix, alert $($alert.number)"
    $path = "repos/$repo/code-scanning/alerts/$($alert.number)/autofix"
    $null = Invoke-GhApi -Method POST -Path $path
    $end = (Get-Date).AddMinutes($cfg.AutofixWaitMinutes)
    do { $a = Invoke-GhApi -Path $path; if ($a.status -ne 'pending') { break }; Start-Sleep -Seconds 5 } while ((Get-Date) -lt $end)
    Write-Host "  $($a.status): $($a.description)"
    if ($a.status -eq 'success') {
        $branch = "fix-autofix-$stamp"; $main = (Invoke-GhApi -Path "repos/$repo/commits/main").sha
        $null = Invoke-GhApi -Method POST -Path "repos/$repo/git/refs" -Body @{ ref = "refs/heads/$branch"; sha = $main }
        $null = Invoke-GhApi -Method POST -Path "$path/commits" -Body @{ target_ref = "refs/heads/$branch"; message = 'Copilot Autofix: permit search' }
        $diff = @((Invoke-GhApi -Path "repos/$repo/compare/main...$branch").files | ForEach-Object { "--- $($_.filename)"; $_.patch }) -join "`n"
        $diff | Set-Content (Join-Path $cfg.StateDir 'autofix.diff') -Encoding UTF8; Write-Host $diff
        $made += @{ fix = 'autofix'; branch = $branch; sha = (Push-Fix $cfg $branch @('odd-names') 'Two tests nobody wrote' -Existing) }
    } else { Write-Warning 'No suggestion this time. That happens: it is best effort. Our own fix takes its place.' }

    Write-Step '4' 'The same two tests for every fix'
    $ours = @('strip-quotes', 'old-cleaner'); if (-not $made) { $ours += 'parameter' }
    foreach ($f in $ours) { $b = "fix-$f-$stamp"; $made += @{ fix = $f; branch = $b; sha = (Push-Fix $cfg $b @($f, 'odd-names') "Fix: $f") } }
    foreach ($m in $made) { $m.pull = (New-Pull $cfg $m.branch "Permit search: $($m.fix)" 'T2·12 step 4. Read the diff before you merge anything.').number }
    foreach ($m in $made) { $null = Invoke-GhApi -Method POST -Path "repos/$repo/actions/workflows/codeql.yml/dispatches" -Body @{ ref = $m.branch } }   # all scans at once
    $table = foreach ($m in $made) {
        $null = Wait-Workflow $cfg 'codeql.yml' $m.sha 'workflow_dispatch'; Wait-Analysis $cfg "refs/heads/$($m.branch)" $m.sha
        $t = Wait-Workflow $cfg 'tests.yml' $m.sha 'pull_request'
        [ordered]@{ fix = $m.fix; pull = $m.pull; branch = $m.branch; sha = $m.sha; tests = $t.conclusion; alertStillThere = [bool](Get-OpenAlerts $cfg "refs/heads/$($m.branch)" | Where-Object { $_.rule.id -eq 'js/sql-injection' }) }
    }
    Save-State $cfg 'fixes.json' ([ordered]@{ ran = (Get-Date).ToString('o'); autofix = $a.status; description = $a.description; table = @($table) })
    $table | ForEach-Object { Write-Host ("  {0,-13} tests: {1,-8} alert: {2}" -f $_.fix, $_.tests, $(if ($_.alertStillThere) { 'still open' } else { 'gone' })) }
    Write-Host "`nRead the diff yourself. Then: ./fixes.ps1 -Phase Merge -Fix $($made[0].fix -replace 'strip-quotes', 'parameter')"
    return
}
$s = Read-State $cfg 'fixes.json'; $pick = @($s.table | Where-Object fix -eq $Fix)[0]
if (-not $pick) { throw "There is no '$Fix' pull request. Run -Phase Propose first." }
if ($pick.tests -ne 'success' -or $pick.alertStillThere) { throw "'$Fix' isn't good enough: tests $($pick.tests), alert $(if ($pick.alertStillThere) { 'still open' } else { 'gone' })." }
if (-not $PSCmdlet.ShouldProcess("$repo, pull request $($pick.pull)", 'merge it (you have read the diff), close the other fixes')) { return }
$sha = Merge-Pull $cfg $pick.pull; Write-Ok "merged pull request $($pick.pull)"
$s.table | Where-Object fix -ne $Fix | ForEach-Object { Close-Pull $cfg $_.pull; Write-Note "closed pull request $($_.pull) ($($_.fix))" }
$null = Wait-Workflow $cfg 'codeql.yml' $sha 'push'; Wait-Analysis $cfg 'refs/heads/main' $sha
$left = @(Get-OpenAlerts $cfg | Where-Object { $_.rule.id -eq 'js/sql-injection' }).Count
Save-State $cfg 'merged.json' ([ordered]@{ ran = (Get-Date).ToString('o'); fix = $Fix; pull = $pick.pull; sqlInjectionLeft = $left })
Write-Ok "open js/sql-injection alerts on main: $left"
