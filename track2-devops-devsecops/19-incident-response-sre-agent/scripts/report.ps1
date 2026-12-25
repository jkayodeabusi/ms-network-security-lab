<#
.SYNOPSIS
    T2·19 Step 7 · the numbers of the night, and the health of the pipeline. -FailOnce first starts a deploy that must fail, to test the pipeline's own alarm.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $FailOnce)
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab; $repo = "repos/$($cfg.Full)"
if ($FailOnce -and $PSCmdlet.ShouldProcess($cfg.Full, 'a deploy to a service that does not exist')) {
    Write-Step '7' 'Does the pipeline shout, too?'
    $since = (Get-Date).AddSeconds(-5); $r = Start-Flow $cfg 'deploy.yml' @{ apps = 'posters' }; Write-Ok "deploy of a service that doesn't exist: $($r.conclusion)"
    $a = Wait-Run -Repo $cfg.Full -Workflow 'alarm.yml' -Since $since -TimeoutSeconds 180; $i = @(Invoke-GhApi -Path "$repo/issues?labels=pipeline&state=open" | ForEach-Object { $_ })[0]
    Write-Ok "alarm: $($a.conclusion), issue $($i.number) '$($i.title)'"; Save-State $cfg 'alarm.json' @{ issue = $i.number; deploy = $r.conclusion }
}
Write-Step '7' 'The night, in minutes'
$r2 = Read-State $cfg 'release-2.json'; $r3 = Read-State $cfg 'release-3.json'; $re = Read-State $cfg 'respond.json'; $al = @(Get-Alerts $cfg)
$al | ForEach-Object { Write-Host "  alert fired $(([DateTimeOffset]$_.startDateTime).UtcDateTime.ToString('HH:mm:ss')) · now $($_.monitorCondition)$(if ($_.monitorConditionResolvedDateTime) { ' at ' + ([DateTimeOffset]$_.monitorConditionResolvedDateTime).UtcDateTime.ToString('HH:mm:ss') })" }
if ($r3) {
    $q = @(Invoke-Kql $cfg "requests | where timestamp > datetime($(([DateTimeOffset]$r2.at).UtcDateTime.AddMinutes(-15).ToString('s'))) and cloud_RoleName == 'shop' and url has '/show/' | summarize pages = sum(itemCount), p95_ms = round(percentile(duration, 95)) by release = application_Version | order by release asc")
    ($q | Format-Table -AutoSize | Out-String).Trim("`r", "`n") | Write-Host; Save-State $cfg 'by-release.json' $q
    $m = { param($a, $b) [math]::Round((([DateTimeOffset]$b) - ([DateTimeOffset]$a)).TotalMinutes, 1) }
    $n = [ordered]@{ until_the_alert = & $m $r2.at $re.alertAt; until_the_fix_was_live = & $m $r2.at $r3.at }; Save-State $cfg 'night.json' $n
    Write-Host "`
  release 2 live → alert: $($n.until_the_alert) min · → fix live: $($n.until_the_fix_was_live) min (time to restore)"
}
Write-Step '7' 'The pipeline'
$runs = @((Invoke-GhApi -Path "$repo/actions/runs?per_page=100").workflow_runs | Select-Object name, event, conclusion, run_attempt, head_sha, run_started_at, updated_at); Save-State $cfg 'runs.json' $runs
Invoke-Native { & node (Join-Path $LabRoot 'tools\pipeline-health.mjs') (Join-Path $cfg.StateDir 'runs.json') } | ForEach-Object { Write-Host "  $_" }
