<#
.SYNOPSIS
    T2·12 Steps 5 and 6 · fix two alerts, dismiss one with a real reason, then put the gate on main.
.DESCRIPTION
    Step 5: the old records lookup gets the same fix, the permits table gets a role instead of PUBLIC. "holidays" stays public, on purpose:
            that alert is dismissed, with a sentence that a stranger can check.
    Step 6: a ruleset. No merge while a required tool reports an alert at "high or higher", or hasn't finished.
.EXAMPLE
    ./triage.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $repo = $cfg.Full
if (-not (Read-State $cfg 'merged.json')) { throw 'Run fixes.ps1 -Phase Merge first.' }
if (-not $PSCmdlet.ShouldProcess($repo, 'merge the clean-up, dismiss one alert, create the ruleset code-scanning-gate')) { return }

Write-Step '5' 'Fix what is wrong, and dismiss what is right'
if (-not (Read-State $cfg 'triage.json')) {
    $branch = 'clean-up-' + (Get-Date).ToString('MMddHHmm')
    $null = Push-Fix $cfg $branch @('clean-up') 'Old records: use a parameter. Permits: one role, not everybody'
    $pr = New-Pull $cfg $branch 'Clean-up: old records and grants'; $sha = Merge-Pull $cfg $pr.number
    $null = Wait-Workflow $cfg 'codeql.yml' $sha 'push'; Wait-Analysis $cfg 'refs/heads/main' $sha
    $open = @(Get-OpenAlerts $cfg); $why = 'Public holidays are meant to be public. The table has two columns: a date and a name.'
    if ($open.Count -ne 1 -or $open[0].rule.id -ne 'ellery/grant-to-public') { throw "Expected one open alert (holidays). Found: $(@($open | ForEach-Object { $_.rule.id }) -join ', ')" }
    $d = Invoke-GhApi -Method PATCH -Path "repos/$repo/code-scanning/alerts/$($open[0].number)" -Body @{ state = 'dismissed'; dismissed_reason = "won't fix"; dismissed_comment = $why }
    Save-State $cfg 'triage.json' ([ordered]@{ ran = (Get-Date).ToString('o'); pull = $pr.number; dismissed = $d.number; state = $d.state; reason = $d.dismissed_reason; comment = $d.dismissed_comment; openAfter = @(Get-OpenAlerts $cfg).Count })
    Write-Ok "alert $($d.number) dismissed: $($d.dismissed_reason). `"$why`""
} else { Write-Note 'done earlier' }

Write-Step '6' 'The gate'
$r = Set-Gate $cfg; Write-Ok "ruleset $($r.name): $($r.enforcement), security alerts at $(Get-GateLevel $cfg)"
Write-Host "`nNext: ./break-it.ps1 -Phase Open, and -Phase Restore right after"
