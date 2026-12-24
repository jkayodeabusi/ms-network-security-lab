<#
.SYNOPSIS
    T2·12 Step 7 · one setting in the gate, "Security alerts: None" (Open), then the same pull request against the right gate (Restore).
.DESCRIPTION
    Open   : the gate stays on, and still says "Alerts: Errors". A pull request brings the old hole back. Our query calls it a warning with
             HIGH security severity. The check is red, and the merge goes through.
    Restore: puts "High or higher" back, takes the page out again, and offers the same pull request. This time the merge is refused.
.EXAMPLE
    ./break-it.ps1 -Phase Open
    ./break-it.ps1 -Phase Restore
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Open', 'Restore')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $repo = $cfg.Full
if (-not (Read-State $cfg 'triage.json')) { throw 'Run triage.ps1 first.' }

function Send-Planning {
    # The pull request that adds the planning page. Tries to merge once the scan has finished.
    $branch = "planning-$Phase-".ToLower() + (Get-Date).ToString('MMddHHmm')
    $sha = Push-Fix $cfg $branch @('planning') 'New page: planning notes'; $pr = New-Pull $cfg $branch 'New page: planning notes'
    $null = Wait-Workflow $cfg 'codeql.yml' $sha 'pull_request'; $ref = "refs/pull/$($pr.number)/merge"
    $a = Wait-For -Minutes 5 -What 'the alert on the pull request' -Test { @(Get-OpenAlerts $cfg $ref | Where-Object { $_.rule.id -eq 'ellery/old-records-lookup' })[0] }
    $check = Wait-For -Minutes 5 -What 'the CodeQL check' -Test { @((Invoke-GhApi -Path "repos/$repo/commits/$sha/check-runs?check_name=CodeQL").check_runs | Where-Object status -eq 'completed')[0] }
    $merged = $true; $said = ''; try { $null = Merge-Pull $cfg $pr.number } catch { $merged = $false; $said = "$_".Replace($cfg.Org, '<test-org>') }
    return [ordered]@{ ran = (Get-Date).ToString('o'); gate = (Get-GateLevel $cfg); pull = $pr.number; severity = $a.rule.severity; security = $a.rule.security_severity_level; check = $check.conclusion; merged = $merged; answer = $said }
}

Write-Step '7' "Break it: $Phase"
if ($Phase -eq 'Open') {
    if (Read-State $cfg 'break-it-Open.json') { throw 'Already open. Run -Phase Restore.' }
    if (-not $PSCmdlet.ShouldProcess($repo, 'set the gate to "Security alerts: None" and merge a page with SQL injection in it')) { return }
    $null = Set-Gate $cfg -SecurityLevel none; Write-Warning 'gate: Alerts = errors, Security alerts = none'
    $r = Send-Planning; Save-State $cfg 'break-it-Open.json' $r
    Write-Host "  alert: $($r.severity), security $($r.security) · check: $($r.check) · merged: $($r.merged)" -ForegroundColor Red
    Write-Host "`nNow restore it: ./break-it.ps1 -Phase Restore" -ForegroundColor Yellow
    return
}
if (-not (Read-State $cfg 'break-it-Open.json')) { throw 'Nothing to restore. Run -Phase Open first.' }
if (-not $PSCmdlet.ShouldProcess($repo, 'put the gate back, take the planning page out, try the same pull request again')) { return }
$null = Set-Gate $cfg; Write-Ok "gate: security alerts at $(Get-GateLevel $cfg)"
$there = Invoke-GhApi -Path "repos/$repo/contents/src/planning.js" -AllowNotFound
if ($there) {
    # Taking it out goes through the gate like everything else
    $branch = 'planning-out-' + (Get-Date).ToString('MMddHHmm'); $main = (Invoke-GhApi -Path "repos/$repo/commits/main").sha
    $null = Invoke-GhApi -Method POST -Path "repos/$repo/git/refs" -Body @{ ref = "refs/heads/$branch"; sha = $main }
    $null = Invoke-GhApi -Method DELETE -Path "repos/$repo/contents/src/planning.js" -Body @{ message = 'Take the planning page out'; sha = $there.sha; branch = $branch }
    $srv = Invoke-GhApi -Path "repos/$repo/contents/src/server.js?ref=$branch"
    $old = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $LabRoot "repos\$($cfg.Repo)\src\server.js")))
    $sha = (Invoke-GhApi -Method PUT -Path "repos/$repo/contents/src/server.js" -Body @{ message = 'Take the planning page out'; content = $old; sha = $srv.sha; branch = $branch }).commit.sha
    $pr = New-Pull $cfg $branch 'Take the planning page out'
    $null = Wait-Workflow $cfg 'codeql.yml' $sha 'pull_request'
    $done = Wait-For -Minutes 5 -What 'the gate to let the clean-up in' -Test { try { Merge-Pull $cfg $pr.number } catch { $null } }
    $null = Wait-Workflow $cfg 'codeql.yml' $done 'push'; Wait-Analysis $cfg 'refs/heads/main' $done; Write-Ok 'the page is out of main'
}
$r = Send-Planning
if ($r.merged) { throw 'It was merged again. Read the ruleset in Settings before you go on.' }
Close-Pull $cfg $r.pull; Save-State $cfg 'break-it-Restore.json' $r
Write-Ok "same page, same alert: refused. $($r.answer -replace '(?s)^.*?"message"\s*:\s*"([^"]+)".*$', '$1')"
