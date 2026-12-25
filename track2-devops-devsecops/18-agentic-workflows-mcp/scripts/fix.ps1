<#
.SYNOPSIS
    T2·18 Step 6 · from work item to production: a bug in Azure Boards, a pull request, a deployment, and how long it took.
.DESCRIPTION
    Needs az login. Creates one work item in your Azure DevOps project. The deployment is a GitHub deployment record: nothing runs anywhere.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $ReportOnly, [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $repo = "repos/$($cfg.Full)"
$ado = "https://dev.azure.com/$($cfg.AdoOrg)/$($cfg.AdoProject)/_apis/wit/workitems"
function Send-Ado([string] $Url, [string] $Method, $Ops) { Invoke-RestMethod -Uri $Url -Method $Method -Headers @{ Authorization = "Bearer $(Get-AdoToken '499b84ac-1321-427f-aa17-267ca6975798/.default')" } -ContentType 'application/json-patch+json' -Body ([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject @($Ops) -Depth 6))) }
function Send-Fix {   # puts fix/ on the branch, only what is different
    foreach ($p in 'src/codes.mjs', 'test/codes.test.mjs') {
        $f = Invoke-GhApi -Path "$repo/contents/${p}?ref=fix/end-date"; $new = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(([IO.File]::ReadAllText((Join-Path $LabRoot "fix/$p")) -replace "`r", '')))
        if (($f.content -replace '\s', '') -ne $new) { $null = Invoke-GhApi -Method PUT -Path "$repo/contents/$p" -Body @{ message = "Guest codes end on their end date ($p)"; branch = 'fix/end-date'; sha = $f.sha; content = $new } }
    }
}
if (-not $ReportOnly -and $PSCmdlet.ShouldProcess($cfg.Full, 'work item, branch, pull request, merge, deployment record')) {
    $s = Read-State $cfg 'fix.json'
    if (-not $s) {
        Write-Step '6' 'A person reads the report, and writes a bug in Azure Boards'
        $w = Send-Ado "$ado/`$Issue?api-version=7.1" 'POST' @(
            @{ op = 'add'; path = '/fields/System.Title'; value = 'Old guest codes still open the door' }, @{ op = 'add'; path = '/fields/System.Tags'; value = 'security; ms-security-lab-t218' },
            @{ op = 'add'; path = '/relations/-'; value = @{ rel = 'Hyperlink'; url = "https://github.com/$($cfg.Full)/issues/3"; attributes = @{ comment = 'GitHub issue 3' } } })
        Write-Ok "work item $($w.id)"
        Write-Step '6' 'The fix, as a pull request'
        $main = (Invoke-GhApi -Path "$repo/git/ref/heads/main").object.sha; $null = Invoke-GhApi -Method POST -Path "$repo/git/refs" -Body @{ ref = 'refs/heads/fix/end-date'; sha = $main }
        Send-Fix
        $pr = Invoke-GhApi -Method POST -Path "$repo/pulls" -Body @{ title = "Guest codes end on their end date AB#$($w.id)"; head = 'fix/end-date'; base = 'main'; body = "Fixes #3`n`nWork item: AB#$($w.id)" }
        Write-Ok "pull request $($pr.number): Fixes #3, AB#$($w.id)"
        $null = Send-Ado "$ado/$($w.id)?api-version=7.1" 'PATCH' @(@{ op = 'add'; path = '/relations/-'; value = @{ rel = 'Hyperlink'; url = $pr.html_url; attributes = @{ comment = "GitHub pull request $($pr.number)" } } })
        $s = [pscustomobject]@{ workItem = $w.id; pull = $pr.number; done = $false }; Save-State $cfg 'fix.json' $s
    }
    if (-not $s.done) {
        Send-Fix; Start-Sleep -Seconds 5
        $end = (Get-Date).AddMinutes(4); do { Start-Sleep -Seconds 4; $c = @((Invoke-GhApi -Path "$repo/commits/$((Invoke-GhApi -Path "$repo/pulls/$($s.pull)").head.sha)/check-runs").check_runs)[0] } until ($c.status -eq 'completed' -or (Get-Date) -gt $end)
        if ($c.conclusion -ne 'success') { throw "the test ended with '$($c.conclusion)'" }
        Write-Ok 'test: green'
        $m = Invoke-GhApi -Method PUT -Path "$repo/pulls/$($s.pull)/merge" -Body @{ merge_method = 'squash' }; Write-Ok 'merged'
        $d = Invoke-GhApi -Method POST -Path "$repo/deployments" -Body @{ ref = $m.sha; environment = 'production'; auto_merge = $false; required_contexts = @(); description = 'T2·18: a record only' }
        $null = Invoke-GhApi -Method POST -Path "$repo/deployments/$($d.id)/statuses" -Body @{ state = 'success' }; Write-Ok 'deployment recorded'
        $s.done = $true; Save-State $cfg 'fix.json' $s
    } else { Write-Note 'the fix is in already' }
}
Write-Step '6' 'From work item to production'
$issues = @(Invoke-GhApi -Path "$repo/issues?state=all" | ForEach-Object { $_ } | Where-Object { -not $_.pull_request } | Sort-Object number | ForEach-Object { @{ number = $_.number; title = $_.title; state = $_.state; created_at = $_.created_at } })
$pulls = @(Invoke-GhApi -Path "$repo/pulls?state=closed" | ForEach-Object { $_ } | ForEach-Object { $n = $_.number   # API version 2026-03-10 has no merge_commit_sha any more
    $first = @(Invoke-GhApi -Path "$repo/pulls/$($_.number)/commits" | ForEach-Object { $_ })[0].commit.committer.date
    @{ number = $_.number; merged_at = $_.merged_at; merge_sha = $(if ($_.merged_at) { (Invoke-Native -DataOnly { & gh pr view $n -R $cfg.Full --json mergeCommit --jq .mergeCommit.oid }) }); first_commit_at = $first; closes = @([regex]::Matches("$($_.body)", '(?i)(?:fixes|closes|resolves) #(\d+)') | ForEach-Object { [int]$_.Groups[1].Value }); workItem = $(if ("$($_.title) $($_.body)" -match 'AB#(\d+)') { [int]$Matches[1] }) } })
$deploys = @(Invoke-GhApi -Path "$repo/deployments" | ForEach-Object { $_ } | ForEach-Object { $st = @(Invoke-GhApi -Path "$repo/deployments/$($_.id)/statuses" | ForEach-Object { $_ })[0]; @{ sha = $_.sha; state = $st.state; at = $st.created_at } })
Save-State $cfg 'flow-data.json' @{ issues = $issues; pulls = $pulls; deploys = $deploys }
Invoke-Native { & node (Join-Path $LabRoot 'tools\flow.mjs') (Join-Path $cfg.StateDir 'flow-data.json') } | ForEach-Object { Write-Host "  $_" }
