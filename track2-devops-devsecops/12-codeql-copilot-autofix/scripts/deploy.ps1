<#
.SYNOPSIS
    T2·12 Steps 1 and 2 · a public repo with a two-year-old hole in it, and the first scan.
.DESCRIPTION
    Free: one public repo in a Free org. CodeQL and Copilot Autofix are free on public repos.
    The app is broken on purpose. It's only scanned and tested, never put on a server.
    Needs: gh with scopes repo and workflow, git, Node.js 24. You must be an owner of the TEST org.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg -NewRepo

Write-Step '1' "$($cfg.Repo): the portal, with its scan workflow"
if (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic) { Write-Note 'the repo exists already, so its code is left alone' }
else { $null = Publish-LabRepo -Org $cfg.Org -Name $cfg.Repo -SourceDir (Join-Path $LabRoot "repos\$($cfg.Repo)") -Topic $cfg.Topic -Visibility public -Message 'Permit search' }
if (-not $PSCmdlet.ShouldProcess($cfg.Full, 'turn default setup off if the org turned it on, then wait for the first scan')) { return }
# Default setup and our own workflow can't both run: default setup blocks other CodeQL uploads
if ((Invoke-GhApi -Path "repos/$($cfg.Full)/code-scanning/default-setup").state -eq 'configured') {
    $null = Invoke-GhApi -Method PATCH -Path "repos/$($cfg.Full)/code-scanning/default-setup" -Body @{ state = 'not-configured' }; Write-Note 'default setup was on, and is off now'
}

Write-Step '2' 'The first scan: three languages and our own checker'
if (Read-State $cfg 'first-scan.json') { Write-Note 'recorded earlier'; return }
$sha = (Invoke-GhApi -Path "repos/$($cfg.Full)/commits/main").sha
$run = Wait-Workflow $cfg 'codeql.yml' $sha 'push'
if ($run.conclusion -ne 'success') { throw "The scan ended with: $($run.conclusion). Read it: gh run view $($run.id) -R $($cfg.Full) --log-failed" }
Wait-Analysis $cfg 'refs/heads/main' $sha
$alerts = @(Get-OpenAlerts $cfg | ForEach-Object { [ordered]@{ number = $_.number; rule = $_.rule.id; severity = $_.rule.severity; security = $_.rule.security_severity_level; tool = $_.tool.name
                                                                 file = $_.most_recent_instance.location.path; line = $_.most_recent_instance.location.start_line } })
Save-State $cfg 'first-scan.json' ([ordered]@{ ran = (Get-Date).ToString('o'); run = $run.id; alerts = $alerts })
$alerts | ForEach-Object { Write-Host ("  #{0}  {1,-24} {2,-7} {3,-8} {4}:{5}" -f $_.number, $_.rule, $_.severity, $_.security, $_.file, $_.line) }
if (-not ($alerts | Where-Object rule -eq 'js/sql-injection')) { throw 'CodeQL did not report js/sql-injection. Read the scan log before you go on.' }
Write-Host "`nNext: ./fixes.ps1 -Phase Propose"
