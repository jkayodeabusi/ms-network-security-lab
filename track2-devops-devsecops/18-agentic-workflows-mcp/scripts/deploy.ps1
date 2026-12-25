<#
.SYNOPSIS
    T2·18 Steps 1 to 3 · the agentic workflow, its rules, and four new issues. The triage starts by itself.
.DESCRIPTION
    Free: one public repo in a Free org. triage.md is the real agentic workflow; a stand-in script plays the AI.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $UpdateCode, [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg -NewRepo

Write-Step '1' 'The repo: triage.md, and the stand-in that plays the AI'
if ((Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic) -and -not $UpdateCode) { Write-Note "$($cfg.Repo) exists already, so its code is left alone" }
else { $null = Publish-LabRepo -Org $cfg.Org -Name $cfg.Repo -SourceDir (Join-Path $LabRoot 'repos\pellwood-app') -Topic $cfg.Topic -Visibility public -Message $(if ($UpdateCode) { 'Code update' } else { 'First version' }) }
if (-not $PSCmdlet.ShouldProcess($cfg.Repo, 'five labels, four issues')) { return }

Write-Step '2' 'The labels the agent may use, and one for people'
foreach ($l in 'app', 'lock', 'security-review', 'needs-human') { if (-not (Invoke-GhApi -Path "repos/$($cfg.Full)/labels/$l" -AllowNotFound)) { $null = Invoke-GhApi -Method POST -Path "repos/$($cfg.Full)/labels" -Body @{ name = $l; color = $(if ($l -eq 'needs-human') { 'C8553D' } else { '577E5F' }) } } }
Write-Ok 'bug, question, app, lock, security-review · needs-human'

Write-Step '3' 'Four issues. Nobody starts the triage: it starts by itself'
if (@(Invoke-GhApi -Path "repos/$($cfg.Full)/issues?state=all" | ForEach-Object { $_ }).Count -ge 4) { Write-Note 'the issues exist'; return }
$since = [DateTimeOffset](Get-Date).AddSeconds(-5)
$numbers = @(foreach ($f in Get-ChildItem (Join-Path $LabRoot 'issues') -Filter *.md | Sort-Object Name) {
    $t = [IO.File]::ReadAllText($f.FullName) -replace "`r", ''; $cut = $t.IndexOf("`n")
    (Invoke-GhApi -Method POST -Path "repos/$($cfg.Full)/issues" -Body @{ title = $t.Substring(0, $cut); body = $t.Substring($cut + 1) }).number })
$all = @(foreach ($n in $numbers) { $r = Receive-Triage $cfg $n $since; Write-Host "`n  issue $n · $($r.title)"; Show-Triage $r; $r })
Save-State $cfg 'triage.json' $all
