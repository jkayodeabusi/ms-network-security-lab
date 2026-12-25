<#
.SYNOPSIS
    T2·14 Steps 4 and 5 · one class of alert, every repo that has it, an owner, a date, a draft fix from Copilot Autofix, and one test.
.DESCRIPTION
    GitHub's own campaigns need Team or Enterprise with Code Security (see paid-campaign.ps1). This does the same work with free parts:
    Start  : one issue per repo, the alert assigned to you, an Autofix draft as a pull request, and the campaign's test in each of them.
             If Autofix has no answer, our own fix takes its place, and the table says so.
    Status : who is where. Reads only.
    Merge  : after you have read the diffs. Merges only what is green: the tests, and the CodeQL check.
             -Repair puts the shared fix on the pull requests that are red.
.EXAMPLE
    ./campaign.ps1 -Phase Start
    ./campaign.ps1 -Phase Merge
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Start', 'Status', 'Merge')] [string] $Phase, [switch] $Repair, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $org = $cfg.Org
function Show-Table($Rows) { $Rows | ForEach-Object { Write-Host ("  {0,-24} alert {1}  pull {2}  fix: {3,-8} tests: {4,-8} CodeQL: {5}" -f $_.repo, $_.alert, $_.pull, $_.fix, $_.tests, $_.codeql) } }
function Update-Checks($Row) {
    $Row.tests = (Wait-Check $cfg $Row.repo $Row.sha 'tests').conclusion; $Row.codeql = (Wait-Check $cfg $Row.repo $Row.sha 'CodeQL').conclusion
}

if ($Phase -eq 'Start') {
    if (Read-State $cfg 'campaign.json') { throw 'The campaign is running already. See -Phase Status.' }
    $mine = @(Get-Alerts $cfg | Where-Object { $_.rule -eq $cfg.Class -and $_.state -eq 'open' }); if (-not $mine) { throw "No open $($cfg.Class) alert. Run scan.ps1 first." }
    if (-not $PSCmdlet.ShouldProcess("$($mine.Count) alerts in $(@($mine.repo | Select-Object -Unique).Count) repos", 'open issues and pull requests')) { return }
    $me = (Invoke-GhApi -Path 'user').login; $due = (Get-Date).AddDays($cfg.CampaignDays).ToString('yyyy-MM-dd'); $stamp = (Get-Date).ToString('MMddHHmm')
    $guide = Get-Content (Join-Path $LabRoot 'campaign\GUIDE.md') -Raw -Encoding UTF8

    Write-Step '4' "Campaign '$($cfg.CampaignName)': $($cfg.Class), until $due"
    $rows = foreach ($a in $mine) {
        $p = "repos/$org/$($a.repo)"
        $null = Invoke-GhApi -Method PATCH -Path "$p/code-scanning/alerts/$($a.number)" -Body @{ assignees = @($me) }
        $issue = Invoke-GhApi -Method POST -Path "$p/issues" -Body @{ title = "Campaign: $($cfg.CampaignName) (until $due)"; assignees = @($me); body = "Alert $($a.number), ``$($a.file)``. Owner: ``$($a.team)``. Questions: ``$($cfg.SecurityTeam)``.`n`n$guide" }
        $null = Invoke-GhApi -Method POST -Path "$p/code-scanning/alerts/$($a.number)/autofix"                 # all of them at once
        Write-Ok "$($a.repo): alert $($a.number) for $($a.team), issue $($issue.number)"
        [pscustomobject]@{ repo = $a.repo; alert = $a.number; team = $a.team; issue = $issue.number; due = $due; pull = 0; branch = "campaign-$stamp"; sha = ''; autofix = ''; says = ''; fix = ''; tests = ''; codeql = ''; merged = $false }
    }
    Write-Step '5' 'Copilot Autofix writes the drafts, one test judges them all'
    foreach ($r in $rows) {
        $p = "repos/$org/$($r.repo)"; $path = "$p/code-scanning/alerts/$($r.alert)/autofix"; $end = (Get-Date).AddMinutes($cfg.AutofixWaitMinutes)
        do { $x = Invoke-GhApi -Path $path; if ($x.status -ne 'pending') { break }; Start-Sleep -Seconds 5 } while ((Get-Date) -lt $end)
        $r.autofix = $x.status; $r.says = $x.description
        if ($x.status -eq 'success') {
            $null = Invoke-GhApi -Method POST -Path "$p/git/refs" -Body @{ ref = "refs/heads/$($r.branch)"; sha = (Invoke-GhApi -Path "$p/commits/main").sha }
            $null = Invoke-GhApi -Method POST -Path "$path/commits" -Body @{ target_ref = "refs/heads/$($r.branch)"; message = 'Copilot Autofix: stay inside the folder' }
            @((Invoke-GhApi -Path "$p/compare/main...$($r.branch)").files | ForEach-Object { "--- $($_.filename)"; $_.patch }) -join "`n" | Set-Content (Join-Path $cfg.StateDir "autofix-$($r.repo).diff") -Encoding UTF8
            $r.fix = 'autofix'; $r.sha = Push-Files $cfg $r.repo $r.branch @('campaign\repo') 'The campaign test' -Existing
        } else { $r.fix = 'ours'; $r.sha = Push-Files $cfg $r.repo $r.branch @('campaign\repo', 'fixes\stay-inside') 'Stay inside the folder' }
        $r.pull = (New-Pull $cfg $r.repo $r.branch "Campaign: $($cfg.CampaignName)" "Closes #$($r.issue). Draft by: $($r.fix). Read it before you merge it.").number
    }
    foreach ($r in $rows) { Update-Checks $r }
    Show-Table $rows; Save-State $cfg 'campaign.json' @($rows)
    Write-Host "`nRead the diffs (state\autofix-*.diff). Then: ./campaign.ps1 -Phase Merge"; return
}
$rows = @(Read-State $cfg 'campaign.json' | ForEach-Object { $_ }); if (-not $rows) { throw 'Run -Phase Start first.' }
if ($Phase -eq 'Status') { Show-Table $rows; return }

$red = @($rows | Where-Object { -not $_.merged -and ($_.tests -ne 'success' -or $_.codeql -ne 'success') })
if ($red -and $Repair -and $PSCmdlet.ShouldProcess(($red.repo -join ', '), 'put our fix on the red pull requests')) {
    foreach ($r in $red) { $r.sha = Push-Files $cfg $r.repo $r.branch @('fixes\stay-inside') 'The shared fix from the guide' -Existing; $r.fix = 'repaired' }
    foreach ($r in $red) { Update-Checks $r }; Save-State $cfg 'campaign.json' @($rows)
}
$go = @($rows | Where-Object { -not $_.merged -and $_.tests -eq 'success' -and $_.codeql -eq 'success' })
if ($go -and $PSCmdlet.ShouldProcess("$($go.Count) pull requests", 'merge them (you have read the diffs)')) {
    foreach ($r in $go) { $r.sha = Merge-Pull $cfg $r.repo $r.pull; $r.merged = $true; Write-Ok "$($r.repo): merged pull request $($r.pull)" }
    Save-State $cfg 'campaign.json' @($rows)
    foreach ($r in $go) { Wait-Scan $cfg $r.repo 'refs/heads/main' $r.sha }
}
Show-Table $rows; $a = @(Get-Alerts $cfg); Save-State $cfg 'alerts-after.json' $a
$left = @($a | Where-Object { $_.rule -eq $cfg.Class -and $_.state -eq 'open' }).Count
Write-Host "  $($cfg.Class): $(@($a | Where-Object { $_.rule -eq $cfg.Class -and $_.state -eq 'fixed' }).Count) fixed, $left open. Dismissed: $(@($a | Where-Object state -eq 'dismissed').Count)" -ForegroundColor $(if ($left) { 'Yellow' } else { 'Green' })
if ($left) { Write-Host '  Red ones: read them, then ./campaign.ps1 -Phase Merge -Repair' } else { Write-Host "`nNext: ./gate.ps1" }
