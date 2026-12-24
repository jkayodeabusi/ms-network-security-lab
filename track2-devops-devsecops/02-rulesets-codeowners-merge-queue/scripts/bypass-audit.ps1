<#
.SYNOPSIS
    T2·02 Step 9 · read-only: who bypassed a rule, and which rulesets still allow it. Run it on a schedule.
.DESCRIPTION
    Exit code 1 if anyone is on a bypass list, or if there was a bypass in the period. Needs: gh with scope repo.
#>
[CmdletBinding()]
param([ValidateSet('hour', 'day', 'week', 'month')] [string] $Period = 'week')

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
$repo = "$($cfg.Org)/$($cfg.Repo)"

Write-Step '9' "Bypass audit, last $Period"
$holes = @(foreach ($r in @(Invoke-GhApi -Path "repos/$repo/rulesets" | ForEach-Object { $_ })) {
    foreach ($a in @((Invoke-GhApi -Path "repos/$repo/rulesets/$($r.id)").bypass_actors | Where-Object { $_ })) {
        [pscustomobject]@{ Ruleset = $r.name; Actor = "$($a.actor_type) $($a.actor_id)"; Mode = $a.bypass_mode }
    }
})
$used = @(Invoke-GhApi -Path "repos/$repo/rulesets/rule-suites?rule_suite_result=bypass&time_period=$Period&per_page=100" | ForEach-Object { $_ })
if ($holes) { $holes | Format-Table -AutoSize | Out-String | Write-Host } else { Write-Ok 'nobody is on a bypass list' }
if ($used) { $used | Select-Object pushed_at, ref, @{ n = 'before'; e = { $_.before_sha.Substring(0, 7) } }, @{ n = 'after'; e = { $_.after_sha.Substring(0, 7) } }, result | Format-Table -AutoSize | Out-String | Write-Host }
else { Write-Ok "no bypass in the last $Period" }
@{ ran = (Get-Date).ToString('o'); listed = $holes.Count; used = $used.Count } | ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir 'bypass-audit.json') -Encoding UTF8
exit $(if ($holes -or $used) { 1 } else { 0 })
