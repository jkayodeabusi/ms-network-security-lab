<#
.SYNOPSIS
    T2·02 · deletes the lab repo (rulesets and PRs go with it), the two lab teams and, if you made it, the org ruleset.
.DESCRIPTION
    Deletes a repo only if it carries the lab topic, and a team only if its description does. Deleting can't be undone;
    you're asked per item (or -Force). -KeepRepos leaves the repo and teams and removes only the org ruleset.
    Needs: gh with scopes repo, admin:org, plus delete_repo unless -KeepRepos (gh auth refresh -s delete_repo).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $Force, [switch] $KeepRepos, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes $(if ($KeepRepos) { @('repo', 'admin:org') } else { @('repo', 'admin:org', 'delete_repo') })
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $repo = "$org/$($cfg.Repo)"
if ($Force) { $ConfirmPreference = 'None' }

if ($cfg.EnableOrgRuleset) {
    $r = @(Invoke-GhApi -Path "orgs/$org/rulesets" | ForEach-Object { $_ } | Where-Object name -eq 'org-baseline')[0]
    if ($r -and $PSCmdlet.ShouldProcess("$org ruleset org-baseline", 'delete')) { $null = Invoke-GhApi -Method DELETE -Path "orgs/$org/rulesets/$($r.id)"; Write-Ok 'org ruleset deleted' }
}
if ($KeepRepos) { Write-Note 'repo and teams kept'; return }
if ((Get-LabRepo -Org $org -Name $cfg.Repo -Topic $cfg.Topic) -and $PSCmdlet.ShouldProcess($repo, 'DELETE repository (cannot be undone)')) {
    $null = Invoke-GhApi -Method DELETE -Path "repos/$repo"; Write-Ok "deleted $repo"
}
foreach ($t in $cfg.OwnersTeam, $cfg.DevelopersTeam) {
    $team = Invoke-GhApi -Path "orgs/$org/teams/$t" -AllowNotFound
    if (-not $team) { continue }
    if ("$($team.description)" -notmatch [regex]::Escape($cfg.Topic)) { Write-Note "skipping team $t (not made by this lab)"; continue }
    if ($PSCmdlet.ShouldProcess("$org team $t", 'delete')) { $null = Invoke-GhApi -Method DELETE -Path "orgs/$org/teams/$t"; Write-Ok "deleted team $t" }
}
if (-not $WhatIfPreference) { Get-ChildItem $cfg.StateDir -Filter '*.json' | Remove-Item -Confirm:$false }
