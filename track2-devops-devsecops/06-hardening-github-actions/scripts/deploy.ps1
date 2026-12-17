<#
.SYNOPSIS
    T2·06 · Hardening GitHub Actions Runners and Workflows Against Supply Chain Attacks. Creates the lab repos in your
    TEST org. Org-wide settings are NOT changed here: that's apply-org-policy.ps1, run after attack-sim.ps1.
.DESCRIPTION
    Step 10 setup-tool        the demo action, tagged v1 (prints "setup-tool v1 OK")
    Step 3  quillstack-sdk    caller of setup-tool@v1, onboarded to the lockfile (gh actions-lock runs before the push)
    Step 3  quillstack-legacy the same caller, no lockfile
    Step 5-8 quillstack-vulnerable (PRIVATE) and quillstack-fixed (onboarded to the lockfile, "release" environment
            with you as required reviewer)
    Needs: GitHub CLI signed in with scopes repo, workflow (gh auth login; gh auth setup-git), and the gh extension
    github/gh-actions-lock (installed for you after confirmation). Cost: free minutes on public repos; a few minutes of
    your private-repo allowance for quillstack-vulnerable.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
$repos = Join-Path (Split-Path -Parent $PSScriptRoot) 'repos'
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org
$state = [ordered]@{ org = $org; started = (Get-Date).ToString('o') }

Write-Step '10' "Demo action $org/$($cfg.ActionRepo), tagged $($cfg.ReleaseTag)"
$state.action_v1_sha = Publish-LabRepo -Org $org -Name $cfg.ActionRepo -SourceDir (Join-Path $repos 'setup-tool') -Topic $cfg.Topic `
    -Visibility $cfg.Visibility -Message 'T2·06 · demo action setup-tool v1' -Tag $cfg.ReleaseTag

Write-Step '3' 'Lockfile: install the CLI extension, then lock quillstack-sdk and quillstack-fixed'
Install-ActionsLock
$lock = { Invoke-ActionsLock }
$state.locked_sha = Publish-LabRepo -Org $org -Name $cfg.LockedRepo -SourceDir (Join-Path $repos $cfg.LockedRepo) -Topic $cfg.Topic `
    -Visibility $cfg.Visibility -Message 'T2·06 · caller of setup-tool@v1, onboarded to actions.lock' -BeforeCommit $lock
$state.unlocked_sha = Publish-LabRepo -Org $org -Name $cfg.UnlockedRepo -SourceDir (Join-Path $repos $cfg.UnlockedRepo) -Topic $cfg.Topic `
    -Visibility $cfg.Visibility -Message 'T2·06 · the same caller, no lockfile'

Write-Step '5-8' 'Vulnerable and fixed workflow pairs'
$null = Publish-LabRepo -Org $org -Name $cfg.VulnerableRepo -SourceDir (Join-Path $repos $cfg.VulnerableRepo) -Topic $cfg.Topic `
    -Visibility $cfg.VulnerableVisibility -Message 'T2·06 · vulnerable workflows (private, owner-only triggers)'
$null = Publish-LabRepo -Org $org -Name $cfg.FixedRepo -SourceDir (Join-Path $repos $cfg.FixedRepo) -Topic $cfg.Topic `
    -Visibility $cfg.Visibility -Message 'T2·06 · fixed workflows, onboarded to actions.lock' -BeforeCommit $lock
foreach ($r in @($cfg.VulnerableRepo, $cfg.FixedRepo)) {
    # The workflows' safety rail: only this login may trigger them (a repo variable; never committed to the repo)
    if ($PSCmdlet.ShouldProcess("$org/$r", 'repo variable LAB_TRIGGER_USER = you')) {
        $login = (Invoke-GhApi -Path 'user').login
        $have = Invoke-GhApi -Path "repos/$org/$r/actions/variables/LAB_TRIGGER_USER" -AllowNotFound
        if ($have) { $null = Invoke-GhApi -Method PATCH -Path "repos/$org/$r/actions/variables/LAB_TRIGGER_USER" -Body @{ name = 'LAB_TRIGGER_USER'; value = $login } }
        else { $null = Invoke-GhApi -Method POST -Path "repos/$org/$r/actions/variables" -Body @{ name = 'LAB_TRIGGER_USER'; value = $login } }
        Write-Ok "$r · LAB_TRIGGER_USER set"
    }
}
if ($PSCmdlet.ShouldProcess("$org/$($cfg.FixedRepo)", "environment 'release' with you as required reviewer")) {
    $me = Invoke-GhApi -Path 'user'
    $null = Invoke-GhApi -Method PUT -Path "repos/$org/$($cfg.FixedRepo)/environments/release" `
        -Body @{ reviewers = @(@{ type = 'User'; id = $me.id }); prevent_self_review = $false }
    Write-Ok "environment release: reviewer = you"
}

if (-not $WhatIfPreference) { $state | ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir 'deploy.json') -Encoding UTF8 }
Write-Host ''
Write-Host 'Next: ./audit-pins.ps1, then ./attack-sim.ps1, then ./break-it.ps1 (before the org policy), then ./apply-org-policy.ps1.' -ForegroundColor Cyan
