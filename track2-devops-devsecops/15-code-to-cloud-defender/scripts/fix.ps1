<#
.SYNOPSIS
    T2·15 Step 5 · the number one goes to its owner, with the reason. Copilot Autofix writes the draft, a test judges it, a person merges it.
.DESCRIPTION
    Start : opens one issue in the repo the running image came from, assigned to you, with what we know about where it runs.
            Then an Autofix draft as a pull request, plus our test.
    Merge : after you have read the diff. Merges only when the tests and CodeQL are green. The new image ships by itself.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Start', 'Merge')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $org = $cfg.Org
if ($Phase -eq 'Start') {
    foreach ($f in 'alerts.json', 'running.json') { if (-not (Read-State $cfg $f)) { throw 'Run map.ps1 first.' } }
    $top = @((Invoke-Tool 'rank.mjs' @((Join-Path $cfg.StateDir 'alerts.json'), (Join-Path $cfg.StateDir 'running.json'), (Join-Path $cfg.StateDir 'connected.json'), '--json') | Out-String | ConvertFrom-Json) | ForEach-Object { $_ })[0]
    if (-not $PSCmdlet.ShouldProcess("$($top.repo), alert $($top.number)", 'open an issue and a pull request')) { return }
    $p = "repos/$org/$($top.repo)"; $me = (Invoke-GhApi -Path 'user').login; $run = @(Read-State $cfg 'running.json' | ForEach-Object { $_ } | Where-Object { $_.repo -eq $top.repo })[0]
    Write-Step '5' "$($top.repo) goes first: $($top.rule), $($top.place), $($top.holds)"
    $body = "**Please fix this one first.** By severity it's number $($top.severityRank). By where it runs, it's number 1.`n`n| | |`n|---|---|`n| Alert | $($top.rule), ``$($top.file)`` |`n| Runs as | ``$($run.app)``, built from commit ``$($run.commit.Substring(0, 7))`` |`n| Reachable from | **$($top.place)** |`n| Next to it | **$($top.holds)** |`n| Owner | ``$(Get-Owner $top.repo)`` |"
    $issue = Invoke-GhApi -Method POST -Path "$p/issues" -Body @{ title = "Fix first: $($top.rule) runs on the internet"; assignees = @($me); body = $body }
    Write-Ok "issue $($issue.number) for $(Get-Owner $top.repo)"
    $path = "$p/code-scanning/alerts/$($top.number)/autofix"; $null = Invoke-GhApi -Method POST -Path $path
    $x = Wait-For -Minutes 5 -Every 5 -What 'Autofix' -Test { $s = Invoke-GhApi -Path $path; if ($s.status -ne 'pending') { $s } }
    $branch = "fix-first-$((Get-Date).ToString('MMddHHmm'))"; $by = 'Copilot Autofix'
    if ($x.status -eq 'success') {
        $null = Invoke-GhApi -Method POST -Path "$p/git/refs" -Body @{ ref = "refs/heads/$branch"; sha = (Invoke-GhApi -Path "$p/commits/main").sha }
        $null = Invoke-GhApi -Method POST -Path "$path/commits" -Body @{ target_ref = "refs/heads/$branch"; message = 'Copilot Autofix: keep the words out of the query' }
        @((Invoke-GhApi -Path "$p/compare/main...$branch").files | ForEach-Object { "--- $($_.filename)"; $_.patch }) -join "`n" | Set-Content (Join-Path $cfg.StateDir 'autofix.diff') -Encoding UTF8
        $sha = Push-Files $cfg $top.repo $branch @('fixes\viewer-test') 'A test: the search box never gives away viewers' -Existing
    } else { $by = 'us, Autofix had no answer'; $sha = Push-Files $cfg $top.repo $branch @('fixes\bound-search', 'fixes\viewer-test') 'Keep the words out of the query' }
    $pull = New-Pull $cfg $top.repo $branch 'Keep the visitor''s words out of the query' "Closes #$($issue.number). Draft by: $by. Read it before you merge it."
    $t = (Wait-Check $cfg $top.repo $sha 'tests').conclusion; $q = (Wait-Check $cfg $top.repo $sha 'CodeQL').conclusion
    Save-State $cfg 'fix.json' ([ordered]@{ repo = $top.repo; alert = $top.number; issue = $issue.number; pull = $pull.number; draft = $by; says = $x.description; sha = $sha; tests = $t; codeql = $q; merged = $false })
    Write-Ok "pull request $($pull.number), draft by $by. tests: $t, CodeQL: $q"
    Write-Host "`nRead the diff (state\autofix.diff). Then: ./fix.ps1 -Phase Merge"; return
}
$f = Read-State $cfg 'fix.json'; if (-not $f) { throw 'Run -Phase Start first.' }
if ($f.tests -ne 'success' -or $f.codeql -ne 'success') { throw "Not green: tests $($f.tests), CodeQL $($f.codeql). Nothing was merged." }
if (-not $f.merged) {
    if (-not $PSCmdlet.ShouldProcess("$($f.repo), pull request $($f.pull)", 'merge it (you have read the diff). It ships to the internet by itself')) { return }
    $since = (Get-Date).AddSeconds(-5); $sha = Merge-Pull $cfg $f.repo $f.pull; $f.merged = $true; $f.sha = $sha; Save-State $cfg 'fix.json' $f; Write-Ok "merged pull request $($f.pull)"
    $run = Wait-Run -Repo "$org/$($f.repo)" -Workflow 'ship.yml' -Since $since -TimeoutSeconds 900
    if ($run.conclusion -ne 'success') { throw 'The merge is in, but the new image did not ship. The old one is still running.' }
    Wait-Scan $cfg $f.repo 'refs/heads/main' $sha
}
$a = Invoke-GhApi -Path "repos/$org/$($f.repo)/code-scanning/alerts/$($f.alert)"; $r = @(Get-Running $cfg | Where-Object repo -eq $f.repo)[0]
Write-Ok "alert $($f.alert): $($a.state). Running now: commit $($r.commit.Substring(0, 7)), merged: commit $($f.sha.Substring(0, 7))"
if ($r.commit -ne $f.sha) { Write-Host '  The running app is NOT the fixed one yet.' -ForegroundColor Red }
