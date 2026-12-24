<#
.SYNOPSIS
    T2·13 Steps 4 to 6 · the gate, the big update through the gate, then two newcomers that must not come in.
.DESCRIPTION
    Step 4: a ruleset makes the dependency-review check required.
    Step 5: Dependabot security updates on, grouped. We record what Dependabot opens. Then our own update: first without the licence
            exceptions (refused), then with them (merged). It closes almost every alert at once.
    Step 6: a package that "the assistant" suggested, with a critical hole. And a package with the wrong licence. Both by pull request.
.EXAMPLE
    ./gate.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $repo = $cfg.Full
if (-not (Read-State $cfg 'licences.json')) { throw 'Run deploy.ps1 first.' }
if (-not $PSCmdlet.ShouldProcess($repo, 'create the ruleset dependency-gate, turn on security updates, merge one update, offer two bad pull requests')) { return }

Write-Step '4' 'The gate'
$r = Set-Gate $cfg; Write-Ok "ruleset $($r.name): $($r.enforcement). The check dependency-review is required"

Write-Step '5' 'The big update, through the gate'
if (-not (Read-State $cfg 'dependabot.json')) {
    $null = Invoke-GhApi -Method PUT -Path "repos/$repo/automated-security-fixes"; Write-Ok 'Dependabot security updates: on, grouped by .github/dependabot.yml'
    $found = $null
    try { $found = Wait-For -Minutes $cfg.DependabotWaitMinutes -Every 30 -What 'security updates from Dependabot' -Test {
            $p = @(Invoke-GhApi -Path "repos/$repo/pulls?state=open&per_page=50" | ForEach-Object { $_ } | Where-Object { $_.user.login -eq 'dependabot[bot]' -and $_.head.ref -like '*-security-*' }); if ($p) { , $p }   # version updates came by themselves in step 1
        } } catch { Write-Note 'no pull request from Dependabot yet. It works in its own time, so we go on' }
    Save-State $cfg 'dependabot.json' ([ordered]@{ ran = (Get-Date).ToString('o'); pulls = @($found | Where-Object { $_ } | ForEach-Object { [ordered]@{ number = $_.number; title = $_.title } }) })
}
@((Read-State $cfg 'dependabot.json').pulls) | Where-Object { $_ } | ForEach-Object { Write-Host "  Dependabot #$($_.number): $($_.title)" }
if (-not (Read-State $cfg 'update.json')) {
    $first = Send-Change $cfg 'update' @('update') 'Update every package' -Close
    if ($first.merged) { throw 'The update went in without the licence exceptions. Is the gate on, and does the check run?' }
    Write-Ok "without exceptions: refused ($($first.review)). $($first.answer)"
    $second = Send-Change $cfg 'update-ok' @('update', 'exceptions') 'Update every package, with two licence exceptions' -Close
    if (-not $second.merged) { throw "The update was refused: $($second.answer) Read the run: gh run view $($second.run) -R $repo" }
    $left = @(Wait-AlertCount $cfg -Below 100)
    Save-State $cfg 'update.json' ([ordered]@{ ran = (Get-Date).ToString('o'); first = $first; second = $second; before = @(Read-State $cfg 'alerts.json' | ForEach-Object { $_ }).Count; after = $left.Count
                                               left = @($left | ForEach-Object { "$($_.dependency.package.name) $($_.security_advisory.severity)" }) })
}
$u = Read-State $cfg 'update.json'; Write-Ok "alerts: $($u.before) before, $($u.after) after"

Write-Step '6' 'Two newcomers'
if (-not (Read-State $cfg 'newcomers.json')) {
    $agent = Send-Change $cfg 'route-rules' @('agent') 'Route rules: add jsonpath-plus (suggested by the assistant)' -Close
    $waybill = Send-Change $cfg 'waybill' @('waybill') 'Read scanned waybills: add mupdf' -Close
    Save-State $cfg 'newcomers.json' ([ordered]@{ agent = $agent; waybill = $waybill })
}
$n = Read-State $cfg 'newcomers.json'
foreach ($x in $n.agent, $n.waybill) { if ($x.merged) { throw "Merged, and it should not be: $($x.title)" }; Write-Ok "refused: $($x.title). $($x.answer)" }
Write-Host "`nNext: ./break-it.ps1 -Phase Open, and -Phase Restore right after"
