<#
.SYNOPSIS
    T2·14 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -NewRepos; $org = $cfg.Org; $T = New-ResultTable
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }
function Add-Skip([string] $Step, [string] $Check, [string] $Script) { Add-Result $T $Step $Check 'SKIP' "run $Script" }

if (-not (Read-State $cfg 'prevent.json')) { Add-Skip '1' 'the lab repos' 'deploy.ps1'; exit (Show-Results $T) }
$null = Start-Lab $PSScriptRoot
Add-Bool '1' 'six repos, each with an owner file' (@($cfg.Repos | Where-Object { Invoke-GhApi -Path "repos/$org/$_/contents/.github/CODEOWNERS" -AllowNotFound }).Count -eq 6)
$role = @((Invoke-GhApi -Path "orgs/$org/organization-roles").roles | Where-Object name -eq 'security_manager')[0]
Add-Bool '2' 'the security team is security manager' (@(Invoke-GhApi -Path "orgs/$org/organization-roles/$($role.id)/teams" | ForEach-Object { $_ } | ForEach-Object slug) -contains $cfg.SecurityTeam)
Add-Bool '2' 'day one: prevention reached all six repos' (@(Read-State $cfg 'prevent.json' | ForEach-Object { $_ } | Where-Object { $_.configuration -eq 'brackenfold-1-prevent' -and $_.status -in 'enforced', 'attached' }).Count -eq 6)
$push = @($cfg.Repos | Where-Object { (Invoke-GhApi -Path "repos/$org/$_").security_and_analysis.secret_scanning_push_protection.status -eq 'enabled' })
Add-Bool '2' 'push protection is on in every repo' ($push.Count -eq 6)
$defaults = @(Invoke-GhApi -Path "orgs/$org/code-security/configurations/defaults" | ForEach-Object { $_ } | Where-Object { $_.configuration.name -like 'brackenfold-*' })
Add-Bool '2' 'the lab changed nothing for your other new repos' ($defaults.Count -eq 0)

$s = Read-State $cfg 'scan.json'
if ($s) {
    Add-Bool '3' 'a repo admin could not switch push protection off' ($s.pushProtectionAfter -eq 'enabled') "the request was $(if ($s.adminTriedToSwitchOff -eq 'accepted') { 'accepted, and nothing changed' } else { 'refused' })"
    Add-Bool '3' 'the scan configuration is on all six repos now' (@(Get-Attached $cfg | Where-Object { $_.configuration -eq 'brackenfold-2-scan' -and $_.status -in 'enforced', 'attached' }).Count -eq 6)
    Add-Bool '3' 'default setup respects the team that has its own scan' (@($s.setup | Where-Object { $_.repo -in $cfg.OwnScan -and $_.defaultSetup -ne 'configured' }).Count -eq 1)
} else { Add-Skip '3' 'code scanning' 'scan.ps1' }
$c = @(Read-State $cfg 'campaign.json' | ForEach-Object { $_ })
if ($c) {
    $a = @(Get-Alerts $cfg); $mine = @($a | Where-Object rule -eq $cfg.Class)
    Add-Bool '4' 'every campaign alert had an owner, an issue and a date' (-not ($c | Where-Object { -not $_.team -or -not $_.issue -or -not $_.due })) "$($c.Count) repos, until $($c[0].due)"
    Add-Result $T '5' 'who wrote the fixes' 'INFO' (($c | ForEach-Object { "$($_.repo -replace 'brackenfold-'): $($_.fix)" }) -join ', ')
    Add-Bool '5' "every $($cfg.Class) alert is FIXED, not dismissed" ($mine -and -not ($mine | Where-Object state -ne 'fixed')) "$(@($mine | Where-Object state -eq 'fixed').Count) of $($mine.Count)"
} else { Add-Skip '4' 'the campaign' 'campaign.ps1 -Phase Start' }
$g = Read-State $cfg 'gate.json'
if ($g) {
    Add-Bool '6' 'an old alert did not stop a normal change' (@($g.pulls | Where-Object what -eq 'opening-hours')[0].merged -and $g.oldAlertsOpen -gt 0) "$($g.oldAlertsOpen) old alert(s) open in $($g.repo)"
    Add-Bool '6' 'a new hole of the same class was refused' (-not @($g.pulls | Where-Object what -eq 'new-hole')[0].merged)
} else { Add-Skip '6' 'the gate' 'gate.ps1' }
$o = Read-State $cfg 'break-it-Open.json'; $b = Read-State $cfg 'break-it-Restore.json'
if ($o) {
    $was = @(Read-State $cfg 'alerts-open.json' | ForEach-Object { $_ })
    Add-Bool '7' 'one line off: a bot closed every alert without a word' (@($was | Where-Object state -eq 'open').Count -eq 0 -and @($o.helper -match ': closed$').Count -gt 0) "$(@($o.helper -match ': closed$').Count) closed"
    Add-Bool '7' 'line back on: the same bot closed nothing' ($b -and -not ($b.helper -match ': closed$')) $(if (-not $b) { 'RESTORE IT NOW: break-it.ps1 -Phase Restore' } else { "$($b.reopened) opened again" })
} else { Add-Skip '7' 'break-it' 'break-it.ps1' }
Add-Result $T 'paid' "GitHub's own campaigns, org-wide rulesets" 'SKIP' 'need GitHub Team or Enterprise'
exit (Show-Results $T -SavePath (Join-Path $cfg.StateDir 'verify.txt'))
