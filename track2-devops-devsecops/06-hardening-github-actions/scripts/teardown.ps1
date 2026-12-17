<#
.SYNOPSIS
    T2·06 · puts the org Actions settings back from the snapshot, deletes the lab policy, then deletes the lab repos.
.DESCRIPTION
    Restores, from state/org-before.json (taken by apply-org-policy.ps1 before its first change):
      allowed actions + SHA pinning, selected-actions patterns, default token permissions, fork PR approval,
      self-hosted runner access. Deletes the "Require lockfile" policy by its saved id.
    Then deletes only repos that carry the lab topic. Deleting a repo can't be undone; you're asked once (or -Force).
    Azure (only if you deployed bicep/): az group delete -n <your resource group>
    Needs: gh with scopes repo, admin:org, plus delete_repo unless -KeepRepos (gh auth refresh -s admin:org,delete_repo).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $Force, [switch] $KeepRepos, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes $(if ($KeepRepos) { @('repo', 'admin:org') } else { @('repo', 'admin:org', 'delete_repo') })   # delete_repo only when repos go
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $sd = $cfg.StateDir

$polFile = Join-Path $sd 'org-policy.json'
if (Test-Path $polFile) {
    $id = (Get-Content $polFile -Raw | ConvertFrom-Json).id
    if ($PSCmdlet.ShouldProcess("$org policy $id", 'delete')) {
        $null = Invoke-GhApi -Method DELETE -Path "orgs/$org/actions/policies/$id" -AllowNotFound
        Remove-Item $polFile -WhatIf:$false; Write-Ok "policy $id deleted"
    }
}

$snapFile = Join-Path $sd 'org-before.json'
if (Test-Path $snapFile) {
    $s = Get-Content $snapFile -Raw | ConvertFrom-Json
    if ($PSCmdlet.ShouldProcess($org, "restore Actions settings from $snapFile")) {
        $b = @{ enabled_repositories = $s.permissions.enabled_repositories; sha_pinning_required = [bool]$s.permissions.sha_pinning_required }
        if ($s.permissions.allowed_actions) { $b.allowed_actions = $s.permissions.allowed_actions }
        $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions" -Body $b
        if ($s.selected_actions) {
            $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions/selected-actions" -Body @{
                github_owned_allowed = [bool]$s.selected_actions.github_owned_allowed; verified_allowed = [bool]$s.selected_actions.verified_allowed
                patterns_allowed = @($s.selected_actions.patterns_allowed) }
        }
        $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions/workflow" -Body @{
            default_workflow_permissions = $s.workflow.default_workflow_permissions; can_approve_pull_request_reviews = [bool]$s.workflow.can_approve_pull_request_reviews }
        if ($s.fork_approval) { $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions/fork-pr-contributor-approval" -Body @{ approval_policy = $s.fork_approval.approval_policy } }
        if ($s.self_hosted -and $s.self_hosted.enabled_repositories -ne 'selected') {
            $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions/self-hosted-runners" -Body @{ enabled_repositories = $s.self_hosted.enabled_repositories }
        } elseif ($s.self_hosted) { Write-Warning 'self-hosted runners were "selected" before: set the repo list again in Settings > Actions > Runners.' }
        Write-Ok "org Actions settings restored (snapshot $($s.taken))"
        Move-Item $snapFile (Join-Path $sd ("org-before-restored-{0:yyyyMMdd-HHmm}.json" -f (Get-Date))) -WhatIf:$false
    }
} else { Write-Note 'no org snapshot: apply-org-policy.ps1 never changed the org' }

if ($KeepRepos) { return }
$names = @($cfg.ActionRepo, $cfg.LockedRepo, $cfg.UnlockedRepo, $cfg.VulnerableRepo, $cfg.FixedRepo)
$targets = @(foreach ($n in $names) {
    if (-not (Invoke-GhApi -Path "repos/$org/$n" -AllowNotFound)) { continue }
    if (@((Invoke-GhApi -Path "repos/$org/$n/topics").names) -contains $cfg.Topic) { "$org/$n" } else { Write-Note "skipping $org/$n (no '$($cfg.Topic)' topic)" }
})
if (-not $targets) { Write-Ok 'no lab repos to delete'; return }
Write-Host 'Will permanently delete:' -ForegroundColor Yellow; $targets | ForEach-Object { Write-Host "  $_" }
foreach ($t in $targets) {
    if ($Force -or $PSCmdlet.ShouldProcess($t, 'DELETE repository (cannot be undone)')) { $null = Invoke-GhApi -Method DELETE -Path "repos/$t"; Write-Ok "deleted $t" }
}
foreach ($f in 'deploy.json', 'attack-sim.json', 'break-it.json') { $p = Join-Path $sd $f; if (Test-Path $p) { Remove-Item $p -WhatIf:$false } }
