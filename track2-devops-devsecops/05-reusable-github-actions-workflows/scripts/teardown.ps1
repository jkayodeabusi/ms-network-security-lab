<#
.SYNOPSIS
    T2·05 · Deletes the repos this lab created in your test org. Only repos carrying the lab topic are deleted.
.DESCRIPTION
    Needs the delete_repo scope: gh auth refresh -s delete_repo
    Deleting a repo can't be undone. The script lists what it will delete and asks once (skip with -Force).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $Force, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'delete_repo')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org

$names = @($cfg.PlatformRepo, $cfg.DotGithubRepo) + $cfg.ServiceRepos + $cfg.DriftRepos
$targets = @(foreach ($n in $names) {
    $r = Invoke-GhApi -Path "repos/$org/$n" -AllowNotFound
    if (-not $r) { continue }
    $topics = @((Invoke-GhApi -Path "repos/$org/$n/topics").names)
    if ($topics -contains $cfg.Topic) { "$org/$n" } else { Write-Note "skipping $org/$n (no '$($cfg.Topic)' topic: not created by this lab)" }
})
if (-not $targets) { Write-Ok 'nothing to delete'; return }

Write-Host 'Will permanently delete:' -ForegroundColor Yellow; $targets | ForEach-Object { Write-Host "  $_" }
foreach ($t in $targets) {
    if ($Force -or $PSCmdlet.ShouldProcess($t, 'DELETE repository (cannot be undone)')) {
        $null = Invoke-GhApi -Method DELETE -Path "repos/$t"
        Write-Ok "deleted $t"
    }
}
$state = Join-Path $cfg.StateDir 'deploy.json'
if (Test-Path $state) { Remove-Item $state -WhatIf:$false }
