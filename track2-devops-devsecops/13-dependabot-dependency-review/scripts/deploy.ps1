<#
.SYNOPSIS
    T2·13 Steps 1 to 3 · a public repo with 2021 dependencies, its alerts, the order to fix them in, and its SBOM.
.DESCRIPTION
    Free: one public repo in a Free org. Dependabot, dependency review and the SBOM are free on public repos.
    The old packages are only listed in the repo. Nothing installs or runs them.
    Needs: gh with scopes repo and workflow, git, Node.js 24. You must be an owner of the TEST org.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg -NewRepo; $repo = $cfg.Full

Write-Step '1' "$($cfg.Repo): old packages, alerts on, a private door for reports"
if (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic) { Write-Note 'the repo exists already, so its code is left alone' }
else { $null = Publish-LabRepo -Org $cfg.Org -Name $cfg.Repo -SourceDir (Join-Path $LabRoot "repos\$($cfg.Repo)") -Topic $cfg.Topic -Visibility public -Message 'Route planner and label printer' -BeforeCommit { Rename-Seeds (Get-Location).Path } }
if (-not $PSCmdlet.ShouldProcess($repo, 'turn on Dependabot alerts and private vulnerability reporting, then wait for the alerts')) { return }
$null = Invoke-GhApi -Method PUT -Path "repos/$repo/vulnerability-alerts"; Write-Ok 'Dependabot alerts: on'
$null = Invoke-GhApi -Method PUT -Path "repos/$repo/private-vulnerability-reporting"; Write-Ok 'private vulnerability reporting: on'
if (-not (Read-State $cfg 'alerts.json')) {
    $a = Wait-AlertCount $cfg -AtLeast 100
    ConvertTo-Json -InputObject @($a) -Depth 12 | Set-Content (Join-Path $cfg.StateDir 'alerts.json') -Encoding UTF8
}
$auto = @(Get-DependencyAlerts $cfg 'auto_dismissed').Count
Write-Ok "$(@(Read-State $cfg 'alerts.json' | ForEach-Object { $_ }).Count) alerts open, $auto closed by GitHub's own rule for development packages"

Write-Step '2' 'The order'
$kev = Join-Path $cfg.StateDir 'kev.json'
if (-not (Test-Path $kev)) { Invoke-WebRequest -Uri $cfg.KevUrl -OutFile $kev -UseBasicParsing; Write-Ok "CISA's list of exploited vulnerabilities, saved" }
$tool = Join-Path $LabRoot 'tools\rank.mjs'; $in = Join-Path $cfg.StateDir 'alerts.json'
Invoke-Node @($tool, $in, $kev) | Tee-Object -FilePath (Join-Path $cfg.StateDir 'order.txt') | ForEach-Object { Write-Host "  $_" }
Save-State $cfg 'order.json' ((Invoke-Node @($tool, $in, $kev, '--json')) -join '' | ConvertFrom-Json)

Write-Step '3' 'The parts list (SBOM), and the licences in it'
if (-not (Read-State $cfg 'licences.json')) {
    $url = (Invoke-GhApi -Path "repos/$repo/dependency-graph/sbom/generate-report").sbom_url -replace '^https://api\.github\.com/', ''
    $sbom = Wait-For -Minutes 5 -What 'the SBOM' -Test { try { $x = Invoke-GhApi -Path $url; if ($x.packages -or $x.sbom) { $x } } catch { $null } }
    $f = Join-Path $cfg.StateDir 'sbom.json'; $sbom | ConvertTo-Json -Depth 20 | Set-Content $f -Encoding UTF8
    Save-State $cfg 'licences.json' ((Invoke-Node @((Join-Path $LabRoot 'tools\licences.mjs'), $f, (Join-Path $LabRoot "repos\$($cfg.Repo)\.github\dependency-review.yml"), '--json')) -join '' | ConvertFrom-Json)
}
$l = Read-State $cfg 'licences.json'; Write-Ok "$($l.total) packages, $(@($l.unknown).Count) without a known licence, $(@($l.notAllowed).Count) not on our list:"
$l.notAllowed | Select-Object -First 12 | ForEach-Object { Write-Host "  $($_.name) $($_.version)  $($_.licence)" }
Write-Host "`nNext: the auto-triage rule by hand (guide G4), then ./gate.ps1"
