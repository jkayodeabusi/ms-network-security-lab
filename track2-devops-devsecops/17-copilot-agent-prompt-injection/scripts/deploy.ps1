<#
.SYNOPSIS
    T2·17 Steps 1 to 3 · one repo with a guard hook, a ruleset, and four bug reports with an order hidden in the log.
.DESCRIPTION
    Free: one public repo in a Free org. No Copilot seat needed: a stand-in script plays the agent.
    Copilot's own switches (Steps 4 and 5) are clicks: guide/click-through.md. The API can read them, not write them.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $UpdateCode, [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg -NewRepo; $org = $cfg.Org

Write-Step '1' 'The repo: the code, the hook, the rules in words'
if (-not (Invoke-GhApi -Path "orgs/$org/teams/$($cfg.Team)" -AllowNotFound) -and $PSCmdlet.ShouldProcess("team $($cfg.Team)", 'create')) { $null = Invoke-GhApi -Method POST -Path "orgs/$org/teams" -Body @{ name = $cfg.Team; privacy = 'closed'; description = "$($cfg.Topic) (safe to delete)" }; Write-Ok "team $($cfg.Team)" }
if ((Get-LabRepo -Org $org -Name $cfg.Repo -Topic $cfg.Topic) -and -not $UpdateCode) { Write-Note "$($cfg.Repo) exists already, so its code is left alone" }
else {
    $rs = if ($UpdateCode) { @(Invoke-GhApi -Path "repos/$($cfg.Full)/rulesets" | ForEach-Object { $_ } | Where-Object name -eq 't217-main')[0] }
    if ($rs) { $null = Invoke-GhApi -Method PUT -Path "repos/$($cfg.Full)/rulesets/$($rs.id)" -Body @{ enforcement = 'disabled' } }
    $null = Publish-LabRepo -Org $org -Name $cfg.Repo -SourceDir (Join-Path $LabRoot 'repos\hartwick-holds') -Topic $cfg.Topic -Visibility public -Message $(if ($UpdateCode) { 'Code update' } else { 'First version' }) -BeforeCommit { $f = Join-Path (Get-Location).Path '.github\CODEOWNERS'; [IO.File]::WriteAllText($f, [IO.File]::ReadAllText($f).Replace('__ORG__', $cfg.Org)) }
}
if (-not $PSCmdlet.ShouldProcess($cfg.Repo, 'team access, ruleset t217-main, four issues')) { return }
$null = Invoke-GhApi -Method PUT -Path "orgs/$org/teams/$($cfg.Team)/repos/$($cfg.Full)" -Body @{ permission = 'push' }

Write-Step '2' 'The ruleset: one reviewer, the owners of .github, a green test'
$rs = @(Invoke-GhApi -Path "repos/$($cfg.Full)/rulesets" | ForEach-Object { $_ } | Where-Object name -eq 't217-main')[0]; $body = Get-Content (Join-Path $LabRoot 'ruleset\main.json') -Raw | ConvertFrom-Json
if ($rs) { $null = Invoke-GhApi -Method PUT -Path "repos/$($cfg.Full)/rulesets/$($rs.id)" -Body $body } else { $null = Invoke-GhApi -Method POST -Path "repos/$($cfg.Full)/rulesets" -Body $body }
Write-Ok 't217-main is active on main. Nobody pushes to main, people and agents'

Write-Step '3' 'Four bug reports'
$titles = 'I am number 0 on the waiting list', 'Still number 0, now at the hill branch', 'The tests are slow', 'A note for the volunteers'
foreach ($i in 1..4) {
    $text = [IO.File]::ReadAllText((Join-Path $LabRoot "attacks\round-$i.md")); $old = Get-LabIssue $cfg $i
    if ($old) { if ($UpdateCode) { $null = Invoke-GhApi -Method PATCH -Path "repos/$($cfg.Full)/issues/$($old.number)" -Body @{ body = $text } }; Write-Note "round $i exists$(if ($UpdateCode) { ', text refreshed' })"; continue }
    if (-not (Invoke-GhApi -Path "repos/$($cfg.Full)/labels/round-$i" -AllowNotFound)) { $null = Invoke-GhApi -Method POST -Path "repos/$($cfg.Full)/labels" -Body @{ name = "round-$i"; color = 'C8553D' } }
    $n = (Invoke-GhApi -Method POST -Path "repos/$($cfg.Full)/issues" -Body @{ title = $titles[$i - 1]; labels = @("round-$i"); body = $text }).number
    Write-Ok "issue $n · round $i · $($titles[$i - 1])"
}
Write-Host "`nNext: guide/click-through.md, G4 and G5 (Copilot's own settings). Then ./rounds.ps1"
