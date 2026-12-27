<#
.SYNOPSIS
    T2·15 · reads everything back and prints PASS, FAIL, INFO or SKIP per step. Changes nothing.
#>
[CmdletBinding()]
param([switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $org = $cfg.Org; $t = New-ResultTable
$apps = @(Get-Running $cfg)
foreach ($r in $cfg.Ships) {
    $a = @($apps | Where-Object app -eq $r)[0]; $want = $r -eq $cfg.Exposed
    Add-Result $t '1' "$r runs, $(if ($want) { 'on the internet' } else { 'inside only' })" $(if ($a -and $a.internet -eq $want) { 'PASS' } else { 'FAIL' })
    Add-Result $t '3' "$r's image names its own repo" $(if ($a.repo -eq $r) { 'PASS' } else { 'FAIL' }) "commit $("$($a.commit)".PadRight(7).Substring(0, 7)), read from the registry"
}
Add-Result $t '1' 'quillon-recommender runs nowhere' $(if (@($apps | Where-Object repo -eq 'quillon-recommender').Count) { 'FAIL' } else { 'PASS' })
$reg = @(Invoke-Az @('acr', 'list', '-g', $cfg.ResourceGroup) | ForEach-Object { $_ })[0]
Add-Result $t '1' 'The registry has no password' $(if ($reg -and -not $reg.adminUserEnabled) { 'PASS' } else { 'FAIL' })

$p = (Invoke-Arm "/subscriptions/$($cfg.SubscriptionId)/providers/Microsoft.Security/pricings/CloudPosture?api-version=2024-01-01").properties
if ($p.pricingTier -eq 'Standard') { Add-Result $t '2' 'Defender CSPM is on' 'PASS' "free time left: $($p.freeTrialRemainingTime)" } else { Add-Result $t '2' 'Defender CSPM' 'SKIP' 'off. Free for 30 days, then billed: connect.ps1 -EnablePlan' }
$c = @((Invoke-Arm "/subscriptions/$($cfg.SubscriptionId)/providers/Microsoft.Security/securityConnectors?api-version=2024-08-01-preview").value | Where-Object { $_.properties.environmentName -eq 'GitHub' })
if ($c) { Add-Result $t '2' 'GitHub is connected to Defender for Cloud' 'PASS' } else { Add-Result $t '2' 'GitHub connector' 'SKIP' 'not connected. Portal only: guide G2' }

$alerts = @(Get-Alerts $cfg); $f = Read-State $cfg 'fix.json'; $list = Read-State $cfg 'connected.json'
Add-Result $t '4' 'CodeQL alerts on main' 'INFO' (@($alerts | ForEach-Object { "$($_.repo): $($_.rule)" }) -join '; ')
if ($f.merged) {
    $a = Invoke-GhApi -Path "repos/$org/$($f.repo)/code-scanning/alerts/$($f.alert)"
    Add-Result $t '5' 'The number one is fixed, not dismissed' $(if ($a.state -eq 'fixed') { 'PASS' } else { 'FAIL' }) $a.state
    $run = @($apps | Where-Object repo -eq $f.repo)[0]
    Add-Result $t '5' 'And the fixed code is what runs' $(if ($run.commit -eq $f.sha) { 'PASS' } else { 'FAIL' })
} else { Add-Result $t '5' 'The number one' 'SKIP' 'fix.ps1 has not merged yet' }
$i = Read-State $cfg 'infra.json'
if ($i) { Add-Result $t '6' 'The infrastructure pull request was caught' $(if (@($i.new).Count) { 'PASS' } else { 'FAIL' }) "$(@($i.new).Count) new findings" } else { Add-Result $t '6' 'Infrastructure pull request' 'SKIP' 'run infra-pr.ps1' }
Add-Result $t '7' 'Everything is connected' $(if (@($list) -contains '*') { 'PASS' } else { 'FAIL' }) $(if (@($list) -notcontains '*') { 'run break-it.ps1 -Phase Restore' })
exit (Show-Results $t (Join-Path $cfg.StateDir 'verify.txt'))
