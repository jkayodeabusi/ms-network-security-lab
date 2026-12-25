<#
.SYNOPSIS
    T2·14 Step 3 · code scanning, wave by wave. Swaps the configuration, waits for the first results, and shows them by class.
.DESCRIPTION
    First it tries to switch push protection off as a repo admin. The configuration is enforced, so nothing should change.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $org = $cfg.Org
if (-not $PSCmdlet.ShouldProcess("$($cfg.Repos.Count) repos", 'attach "brackenfold-2-scan" and wait for CodeQL')) { return }

Write-Step '3' 'Can a repo admin switch it off?'
$one = "repos/$org/$($cfg.Services[0])"; $answer = 'accepted'
try { $null = Invoke-GhApi -Method PATCH -Path $one -Body @{ security_and_analysis = @{ secret_scanning_push_protection = @{ status = 'disabled' } } } } catch { $answer = Hide-Names $cfg "$_" }
Start-Sleep -Seconds 5; $after = (Invoke-GhApi -Path $one).security_and_analysis.secret_scanning_push_protection.status
Write-Host "  the request: $answer"; Write-Host "  push protection afterwards: $after" -ForegroundColor $(if ($after -eq 'enabled') { 'Green' } else { 'Red' })

Write-Step '3' 'Wave by wave: CodeQL'
$c = Set-Configuration $cfg '2-scan.json'; $s = Join-Configuration $cfg $c $cfg.Repos
$s | ForEach-Object { Write-Host ("  {0,-24} {1,-24} {2}" -f $_.repo, $_.configuration, $_.status) }
$setup = foreach ($r in $cfg.Repos) { $d = Invoke-GhApi -Path "repos/$org/$r/code-scanning/default-setup"; [ordered]@{ repo = $r; defaultSetup = $d.state; languages = @($d.languages); queries = $d.query_suite } }
foreach ($r in $cfg.Services) { Wait-Scan $cfg $r 'refs/heads/main' (Invoke-GhApi -Path "repos/$org/$r/commits/main").sha; Write-Ok "$r is scanned" }
$setup = foreach ($r in $cfg.Repos) { $d = Invoke-GhApi -Path "repos/$org/$r/code-scanning/default-setup"; [ordered]@{ repo = $r; defaultSetup = $d.state; languages = @($d.languages); queries = $d.query_suite } }
$a = @(Get-Alerts $cfg); Save-State $cfg 'alerts-first.json' $a
Save-State $cfg 'scan.json' ([ordered]@{ ran = (Get-Date).ToString('o'); adminTriedToSwitchOff = $answer; pushProtectionAfter = $after; status = @($s); setup = @($setup) })
$setup | ForEach-Object { Write-Host ("  {0,-24} default setup: {1}" -f $_.repo, $_.defaultSetup) }
Invoke-Tool 'campaign.mjs' @((Join-Path $cfg.StateDir 'alerts-first.json')) | ForEach-Object { Write-Host "  $_" }
Write-Host "`nNext: ./campaign.ps1 -Phase Start"
