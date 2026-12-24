<#
.SYNOPSIS
    T2·11 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
$T = New-ResultTable; $repo = "$($cfg.Org)/$($cfg.Repo)"
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }
function Add-Skip([string] $Step, [string] $Check, [string] $Script) { Add-Result $T $Step $Check 'SKIP' "run $Script" }

$r = Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic
if (-not $r) { Add-Skip '1' 'the lab repo' 'deploy.ps1'; exit (Show-Results $T) }
$alerts = Get-Alerts $repo; $s = $r.security_and_analysis
$h = Read-State $cfg 'history.json'
if ($h) { Add-Bool '1' 'the key was found in history, in a file that is not on main' (-not $h.onMainToday) "alert $($h.alert), line $($h.line)" } else { Add-Skip '1' 'the key in the history' 'deploy.ps1' }
Add-Bool '2' 'public, with secret scanning on' ($r.visibility -eq 'public' -and $s.secret_scanning.status -eq 'enabled')
Add-Bool '2' 'push protection on' ($s.secret_scanning_push_protection.status -eq 'enabled')
$x = Read-State $cfg 'rotate-History.json'
if ($x) { Add-Bool '3' 'old key: 200, then 401. Then the alert was closed' ($x.oldBefore -eq '200' -and $x.oldAfter -eq '401' -and @($alerts | Where-Object number -eq $x.alert)[0].resolution -eq 'revoked') } else { Add-Skip '3' 'rotate, then close' 'rotate.ps1' }
$p = Read-State $cfg 'push.json'
if ($p) { Add-Bool '4' 'push with a key: refused. Fixed commit: accepted' ($p.refused -and $p.ruleNamed -and $p.pushedAfterAmend) } else { Add-Skip '4' 'the refused push' 'run-moves.ps1' }
$k = Read-State $cfg 'house-key.json'
if ($k) { Add-Bool '5' 'our own format: GitHub let it in, our check failed the pull request' ($k.githubLetItIn -and $k.found -and -not $k.fullKeyInLog) } else { Add-Skip '5' 'our own key format' 'run-moves.ps1' }
$o = Read-State $cfg 'break-it-Open.json'; $b = Read-State $cfg 'break-it-Restore.json'
if ($o) {
    Add-Bool '6' 'waved through: alert born closed, 0 open, key working' ($o.state -eq 'resolved' -and $o.resolution -eq 'used_in_tests' -and $o.openAlerts -eq 0 -and $o.keyWorks -eq '200')
    Add-Bool '6' 'found again, reopened, rotated' ($b.reopened -and $b.keyWorks -eq '401') $(if (-not $b) { 'RESTORE IT NOW: break-it.ps1 -Phase Restore' })
} else { Add-Skip '6' 'break-it' 'break-it.ps1' }
$dirty = @($alerts | Where-Object { $_.state -eq 'open' -or $_.resolution -in 'used_in_tests', 'false_positive' }).Count
Add-Bool 'end' 'no alert open, none closed without a rotation' ($dirty -eq 0) "$($alerts.Count) alerts in total"
Add-Result $T '7' 'second person for every bypass (paid)' 'INFO' $(if ($s.secret_scanning_delegated_bypass.status) { $s.secret_scanning_delegated_bypass.status } else { 'not available on this plan' })
exit (Show-Results $T -SavePath (Join-Path $cfg.StateDir 'verify.txt'))
