<#
.SYNOPSIS
    T2·19 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab; $T = New-ResultTable; $repo = "repos/$($cfg.Full)"
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }
$v = foreach ($a in 'shop', 'seats', 'mailer') { try { (Invoke-RestMethod "https://$($cfg.Out.appNames.$a).azurewebsites.net/version" -TimeoutSec 60) } catch { $null } }
Add-Bool '1' 'three services answer' (@($v | Where-Object { $_ }).Count -eq 3) (@($v | ForEach-Object { "$($_.role) $($_.version)" }) -join ', ')
$rule = Invoke-Az @('resource', 'show', '-g', $cfg.ResourceGroup, '-n', 'alert-t219-shop-slow', '--resource-type', 'Microsoft.Insights/scheduledQueryRules')
Add-Bool '2' 'the alert watches what visitors feel (p95 of the pages)' ($rule.properties.enabled -and $rule.properties.criteria.allOf[0].query -match 'percentile') "over $($rule.properties.criteria.allOf[0].threshold) ms"
Add-Bool '2' 'one trace goes through shop and seats' ([int]@(Invoke-Kql $cfg 'requests | where timestamp > ago(3h) | summarize s = dcount(cloud_RoleName) by operation_Id | where s > 1 | count')[0].Count -gt 0)
$plan = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String((Invoke-GhApi -Path "$repo/contents/responder/plan.json").content)) | ConvertFrom-Json
Add-Bool '5' 'the responder asks first' ($plan.mode -eq 'review') "mode = $($plan.mode)"
$k4 = @(Read-State $cfg 'kql-4-is-seats-slow.json' | ForEach-Object { $_ }); $r1 = $k4 | Where-Object { $_.release -eq '1' }; $r2 = $k4 | Where-Object { $_.release -eq '2' }
if ($r2) { Add-Bool '4' 'seats: one call as fast as before, many more calls' ($r2.one_call_p95_ms -le 1.5 * $r1.one_call_p95_ms -and $r2.calls_per_page -gt 5 * $r1.calls_per_page) "$($r1.calls_per_page) → $($r2.calls_per_page) calls a page; $($r1.one_call_p95_ms) → $($r2.one_call_p95_ms) ms a call" } else { Add-Result $T '4' 'the queries' 'SKIP' 'run look.ps1 while release 2 is live' }
$re = Read-State $cfg 'respond.json'
if ($re) { Add-Bool '5' 'alert fired, incident written, nothing restarted' ($re.issue -and $re.alertAt -and $re.heldAfter -eq $re.heldBefore) "held seats $($re.heldBefore) → $($re.heldAfter)" } else { Add-Result $T '5' 'the responder' 'SKIP' 'run respond.ps1' }
$o = Read-State $cfg 'break-it-Open.json'; $b = Read-State $cfg 'break-it-Restore.json'
if ($o) { Add-Bool '6' 'autonomous: restarted, seats lost, still slow' ($o.heldBefore -gt 0 -and $o.heldAfter -eq 0 -and $o.p95After -gt 500) "held $($o.heldBefore) → $($o.heldAfter); p95 $($o.p95Before) → $($o.p95After) ms"; Add-Bool '6' 'review again: nothing lost' ($b -and $b.heldAfter -eq $b.heldBefore) $(if ($b) { "held $($b.heldBefore) → $($b.heldAfter)" } else { 'RESTORE IT NOW' }) } else { Add-Result $T '6' 'break-it' 'SKIP' 'run break-it.ps1' }
if (Read-State $cfg 'release-3.json') {
    $q = @(Read-State $cfg 'by-release.json' | ForEach-Object { $_ }); $p3 = ($q | Where-Object { $_.release -eq '3' }).p95_ms; $p2 = ($q | Where-Object { $_.release -eq '2' }).p95_ms
    Add-Bool '7' 'release 3 is fast again' ($p3 -and $p3 -lt 500 -and $p2 -gt 500) "p95 $p2 → $p3 ms"
    Add-Bool '7' 'the alert is resolved' (@(Get-Alerts $cfg | Where-Object { $_.monitorCondition -eq 'Fired' -and [DateTimeOffset]$_.startDateTime -gt [DateTimeOffset](Read-State $cfg 'release-2.json').at }).Count -eq 0)
    Add-Bool '7' 'the incident is closed by the fix' ((Invoke-GhApi -Path "$repo/issues/$($re.issue)").state -eq 'closed') "issue $($re.issue)"
} else { Add-Result $T '7' 'the fix' 'SKIP' 'run release.ps1 -Version 3' }
$al = Read-State $cfg 'alarm.json'; if ($al) { Add-Bool '7' 'a failed deploy becomes an issue' ($al.issue -and $al.deploy -eq 'failure') "issue $($al.issue)" } else { Add-Result $T '7' 'the pipeline alarm' 'SKIP' 'run report.ps1 -FailOnce' }
$ag = @(Invoke-Az @('resource', 'list', '-g', $cfg.ResourceGroup, '--resource-type', 'Microsoft.App/agents')); Add-Result $T '8' 'the real Azure SRE Agent' 'INFO' $(if ($ag.Count) { 'deployed: PAID per hour' } else { 'not deployed (paid)' })
exit (Show-Results $T -SavePath (Join-Path $cfg.StateDir 'verify.txt'))
