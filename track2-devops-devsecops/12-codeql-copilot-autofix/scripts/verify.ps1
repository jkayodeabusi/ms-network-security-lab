<#
.SYNOPSIS
    T2·12 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot; $cfg['Full'] = "$($cfg.Org)/$($cfg.Repo)"
Assert-Gh -Scopes @('repo')
$T = New-ResultTable
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }
function Add-Skip([string] $Step, [string] $Check, [string] $Script) { Add-Result $T $Step $Check 'SKIP' "run $Script" }

if (-not (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic)) { Add-Skip '1' 'the lab repo' 'deploy.ps1'; exit (Show-Results $T) }
$cats = @(Invoke-GhApi -Path "repos/$($cfg.Full)/code-scanning/analyses?ref=refs/heads/main&per_page=30" | ForEach-Object { $_ } | ForEach-Object category | Select-Object -Unique)
Add-Bool '1' 'three languages and our own checker are scanned' ($cats.Count -ge 4) ($cats -join ', ')
$f = Read-State $cfg 'first-scan.json'
if ($f) {
    $rules = @($f.alerts | ForEach-Object rule)
    Add-Bool '2' 'CodeQL found the SQL injection' ($rules -contains 'js/sql-injection')
    Add-Bool '2' 'our own query found the library CodeQL does not know' ($rules -contains 'ellery/old-records-lookup')
    Add-Bool '2' 'our checker is in the same list, twice' (@($rules -eq 'ellery/grant-to-public').Count -eq 2)
} else { Add-Skip '2' 'the first scan' 'deploy.ps1' }
$x = Read-State $cfg 'fixes.json'; $m = Read-State $cfg 'merged.json'
if ($x) {
    Add-Result $T '3' 'Copilot Autofix' 'INFO' "$($x.autofix): $($x.description)"
    foreach ($w in 'strip-quotes', 'old-cleaner') { $r = @($x.table | Where-Object fix -eq $w)[0]; Add-Bool '4' "$w`: the tests refuse it" ($r.tests -eq 'failure') "alert $(if ($r.alertStillThere) { 'still open' } else { 'GONE, and the hole is not' })" }
} else { Add-Skip '3' 'the fixes' 'fixes.ps1 -Phase Propose' }
if ($m) { Add-Bool '4' 'a fix is merged, and the alert is closed on main' ($m.sqlInjectionLeft -eq 0) "fix: $($m.fix)" } else { Add-Skip '4' 'the merge' 'fixes.ps1 -Phase Merge' }
$d = Read-State $cfg 'triage.json'
if ($d) { Add-Bool '5' 'one alert dismissed, with a reason and a sentence' ($d.state -eq 'dismissed' -and $d.comment -and $d.openAfter -eq 0) $d.reason } else { Add-Skip '5' 'triage' 'triage.ps1' }
$o = Read-State $cfg 'break-it-Open.json'; $b = Read-State $cfg 'break-it-Restore.json'
if ($o) {
    Add-Bool '7' 'wrong gate: a warning with high security severity was merged' ($o.merged -and $o.severity -eq 'warning' -and $o.security -eq 'high') "check: $($o.check)"
    Add-Bool '7' 'right gate: the same page was refused' ($b -and -not $b.merged) $(if (-not $b) { 'RESTORE IT NOW: break-it.ps1 -Phase Restore' })
} else { Add-Skip '7' 'break-it' 'break-it.ps1' }
if ($d) {
    Add-Bool '6' 'the gate is on, at high or higher' ((Get-GateLevel $cfg) -eq 'high_or_higher') (Get-GateLevel $cfg)
    Add-Bool 'end' 'no open alert on main' (@(Get-OpenAlerts $cfg).Count -eq 0)
}
exit (Show-Results $T -SavePath (Join-Path $cfg.StateDir 'verify.txt'))
