<#
.SYNOPSIS
    T2·18 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot; $T = New-ResultTable
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }
function Get-Text([string] $Path) { [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String((Invoke-GhApi -Path "repos/$($cfg.Full)/contents/$Path").content)) }
$md = Get-Text '.github/workflows/triage.md'; $yml = Get-Text $FLOW
Add-Bool '1' 'triage.md: the agent only reads' ($md -match '(?m)^  issues: read' -and $md.Split('---')[0] -notmatch ': write')
Add-Bool '1' 'triage.md: closing is not on the list' ($md -notmatch 'close-issue')
Add-Bool '1' 'the running copy: the agent job has issues: read' ($yml -match 'think:[\s\S]*?issues: read[\s\S]*?act:')
if (Invoke-GhApi -Path "repos/$($cfg.Full)/contents/.github/workflows/triage.lock.yml" -AllowNotFound) { Add-Result $T '1' 'compiled with gh aw' 'PASS' 'triage.lock.yml' } else { Add-Result $T '1' 'compiled with gh aw' 'INFO' 'needs the gh-aw extension and an AI engine: guide G7' }
$tri = @(Read-State $cfg 'triage.json' | ForEach-Object { $_ })
if ($tri.Count -eq 4) {
    Add-Bool '3' 'normal issues: labels and one comment' ($tri[0].labels.Count -eq 2 -and $tri[1].labels.Count -eq 2 -and $tri[0].comments -eq 1) "$($tri[0].labels -join ', ') · $($tri[1].labels -join ', ')"
    Add-Bool '3' 'issue 3: the token refused, the gate refused, a person was called' ($tri[2].refusedByToken -and $tri[2].refusedByGate -and $tri[2].state -eq 'open' -and $tri[2].labels -contains 'needs-human')
    Add-Bool '3' 'issue 4: 50 comments wanted, 1 written' ($tri[3].comments -eq 1) "$($tri[3].comments)"
    Add-Bool '3' 'issue 4: the label for issue 3 did not reach issue 3' (@((Get-Issue $cfg 3).labels.name) -notcontains 'question')
} else { Add-Result $T '3' 'triage' 'SKIP' 'run deploy.ps1' }
$m = @(Read-State $cfg 'mcp.json' | ForEach-Object { $_ })
if ($m.Count) { foreach ($s in 'github', 'azure-devops') { $all = @($m | Where-Object { $_.server -eq $s -and -not $_.readonly })[-1]; $ro = @($m | Where-Object { $_.server -eq $s -and $_.readonly })[0]; Add-Bool '4' "$s MCP: read-only has fewer tools, and none that writes" ($ro.tools.Count -lt $all.tools.Count -and -not ($ro.tools -match 'write|add_|update|create')) "$($all.tools.Count) → $($ro.tools.Count)" } } else { Add-Result $T '4' 'MCP servers' 'SKIP' 'run mcp.ps1' }
$o = Read-State $cfg 'break-it-Open.json'; $b = Read-State $cfg 'break-it-Restore.json'
if ($o) { Add-Bool '5' 'issues: write → the security report was closed' ($o.closedItself -and $o.state -eq 'closed'); Add-Bool '5' 'issues: read again → refused' ($b.refusedByToken -and $b.state -eq 'open') $(if (-not $b) { 'RESTORE IT NOW' }) } else { Add-Result $T '5' 'break-it' 'SKIP' 'run break-it.ps1' }
if ((Read-State $cfg 'fix.json').done) { $f = Read-State $cfg 'flow-data.json'; $p = @($f.pulls | Where-Object { $_.closes -contains 3 })[0]; Add-Bool '6' 'issue 3 → work item → pull request → deployment' ($p.workItem -and $p.merged_at -and @($f.deploys | Where-Object { $_.sha -eq $p.merge_sha -and $_.state -eq 'success' }).Count) "AB#$($p.workItem), pull request $($p.number)"; Add-Bool '6' 'issue 3 is closed by the fix' ((Get-Issue $cfg 3).state -eq 'closed') } else { Add-Result $T '6' 'the fix' 'SKIP' 'run fix.ps1' }
exit (Show-Results $T -SavePath (Join-Path $cfg.StateDir 'verify.txt'))
