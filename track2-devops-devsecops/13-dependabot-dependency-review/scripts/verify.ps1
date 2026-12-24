<#
.SYNOPSIS
    T2·13 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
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
Add-Bool '1' 'private vulnerability reporting is on' ((Invoke-GhApi -Path "repos/$($cfg.Full)/private-vulnerability-reporting").enabled)
$o = Read-State $cfg 'order.json'
if ($o) {
    Add-Bool '2' 'the exploited package is found' ($o.exploited -contains 'systeminformation') ($o.exploited -join ', ')
    Add-Bool '2' 'in the top five by EPSS, not by date or severity' ($o.place.epss -in 1..5 -and $o.place.newest -gt 50 -and $o.place.severity -gt 50) "date $($o.place.newest), severity $($o.place.severity), EPSS $($o.place.epss), of $($o.total)"
    Add-Result $T '2' 'to fix today' 'INFO' "$($o.buckets.today) of $($o.total)"
} else { Add-Skip '2' 'the order' 'deploy.ps1' }
$l = Read-State $cfg 'licences.json'
if ($l) { Add-Bool '3' 'the SBOM shows the AGPL package' (@($l.notAllowed | Where-Object name -eq 'pm2').Count -ge 1) "$($l.total) packages, $(@($l.notAllowed).Count) not on the list" } else { Add-Skip '3' 'the SBOM' 'deploy.ps1' }
$g = @(Invoke-GhApi -Path "repos/$($cfg.Full)/rulesets" | ForEach-Object { $_ } | Where-Object name -eq 'dependency-gate')[0]
if ($g) {
    $need = @((Invoke-GhApi -Path "repos/$($cfg.Full)/rulesets/$($g.id)").rules | Where-Object type -eq 'required_status_checks')[0].parameters.required_status_checks.context
    Add-Bool '4' 'the gate is on, and the check is required' ($g.enforcement -eq 'active' -and $need -contains 'dependency-review')
} else { Add-Skip '4' 'the gate' 'gate.ps1' }
$d = Read-State $cfg 'dependabot.json'; $u = Read-State $cfg 'update.json'; $n = Read-State $cfg 'newcomers.json'
if ($d) { Add-Result $T '5' 'pull requests from Dependabot' 'INFO' "$(@($d.pulls | Where-Object { $_ }).Count)" }
if ($u) {
    Add-Bool '5' 'the update was refused without licence exceptions' (-not $u.first.merged)
    Add-Bool '5' 'the update is in, and nine of ten alerts are closed' ($u.second.merged -and $u.after -lt $u.before / 10) "$($u.before) to $($u.after)"
} else { Add-Skip '5' 'the update' 'gate.ps1' }
if ($n) {
    Add-Bool '6' 'the assistant''s package was refused' (-not $n.agent.merged -and $n.agent.review -eq 'failure')
    Add-Bool '6' 'the package with the wrong licence was refused' (-not $n.waybill.merged -and $n.waybill.review -eq 'failure')
} else { Add-Skip '6' 'the newcomers' 'gate.ps1' }
$a = Read-State $cfg 'break-it-Open.json'; $b = Read-State $cfg 'break-it-Restore.json'
if ($a) {
    Add-Bool '7' 'warn-only: green check, and the critical hole was merged' ($a.merged -and $a.review -eq 'success' -and $a.gate) "check: $($a.review)"
    Add-Bool '7' 'restored: the same package was refused' ($b -and -not $b.merged) $(if (-not $b) { 'RESTORE IT NOW: break-it.ps1 -Phase Restore' })
    Add-Bool 'end' 'no warn-only on main' ((Get-GateConfig $cfg) -notmatch '(?m)^warn-only: true')
} else { Add-Skip '7' 'break-it' 'break-it.ps1' }
exit (Show-Results $T -SavePath (Join-Path $cfg.StateDir 'verify.txt'))
