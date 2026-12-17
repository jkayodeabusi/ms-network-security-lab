<#
.SYNOPSIS
    T2·05 · Building Reusable GitHub Actions Workflows for 200 Repositories. Creates the lab repos in your TEST org.
.DESCRIPTION
    Step 2   platform-workflows: the reusable workflow, the composite action and the merge-key test, tagged v1
    Step 9   .github: the org workflow template
    Step 8   orders-api and payments-api: 15-line callers pinned @v1 (their push starts the first CI runs)
    Step 1   legacy-cart: a pasted copy, kept so the drift report has something to find (manual-only, never runs)
    Step 3   starts the merge-key test once (evidence for facts.md A14)
    Then run verify.ps1.
    Needs: GitHub CLI signed in with scopes repo, workflow (gh auth login; gh auth setup-git).
    Cost: public repos use free GitHub-hosted minutes. Nothing is created outside the org in config.
.EXAMPLE
    ./deploy.ps1 -WhatIf     # shows what would be created, changes nothing
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
$lab = Split-Path -Parent $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org
$started = Get-Date

Write-Step '2' "Reusable workflow repo $org/$($cfg.PlatformRepo), tagged $($cfg.ReleaseTag)"
$sha = Publish-LabRepo -Org $org -Name $cfg.PlatformRepo -SourceDir (Join-Path $lab 'platform-workflows') -Topic $cfg.Topic `
    -Visibility $cfg.Visibility -Message 'T2·05 · reusable build workflow + composite action' -Tag $cfg.ReleaseTag
if ($cfg.Visibility -ne 'public' -and $PSCmdlet.ShouldProcess("$org/$($cfg.PlatformRepo)", 'allow access from repos in the org')) {
    # Private/internal reusable workflows: Settings → Actions → General → Access → "Accessible from repositories in the org".
    $null = Invoke-GhApi -Method PUT -Path "repos/$org/$($cfg.PlatformRepo)/actions/permissions/access" -Body @{ access_level = 'organization' }
    Write-Ok 'Actions access: organization'
}
if ($sha -and $PSCmdlet.ShouldProcess("$org/$($cfg.PlatformRepo)", "create release $($cfg.ReleaseTag)")) {
    $rel = Invoke-GhApi -Path "repos/$org/$($cfg.PlatformRepo)/releases/tags/$($cfg.ReleaseTag)" -AllowNotFound
    if (-not $rel) {
        $null = Invoke-GhApi -Method POST -Path "repos/$org/$($cfg.PlatformRepo)/releases" -Body @{
            tag_name = $cfg.ReleaseTag; name = "$($cfg.ReleaseTag) · first stable contract"
            body = 'Inputs: service-name, node-versions, runner-label (default ubuntu-24.04), run-tests. Output: artifact-name. Breaking changes only in a new major.' }
        Write-Ok "release $($cfg.ReleaseTag) created"
    }
}

Write-Step '9' "Org workflow template in $org/$($cfg.DotGithubRepo)"
$null = Publish-LabRepo -Org $org -Name $cfg.DotGithubRepo -SourceDir (Join-Path $lab 'org-dotgithub') -Topic $cfg.Topic `
    -Visibility 'public' -Message 'T2·05 · org workflow template'

Write-Step '8' 'Caller repos (each push starts its first CI run)'
foreach ($r in $cfg.ServiceRepos) {
    $null = Publish-LabRepo -Org $org -Name $r -SourceDir (Join-Path $lab "service-repos\$r") -Topic $cfg.Topic `
        -Visibility $cfg.Visibility -Message "T2·05 · $r calls build-service@$($cfg.ReleaseTag)"
}

Write-Step '1' 'Drifted copy for the drift report'
foreach ($r in $cfg.DriftRepos) {
    $null = Publish-LabRepo -Org $org -Name $r -SourceDir (Join-Path $lab "service-repos\$r") -Topic $cfg.Topic `
        -Visibility $cfg.Visibility -Message "T2·05 · ${r}: a pasted pipeline (manual-only)"
}

Write-Step '3' 'Start the merge-key test once (evidence, not a gate)'
if ($PSCmdlet.ShouldProcess("$org/$($cfg.PlatformRepo)", 'dispatch anchors-merge-key-test.yml')) {
    $out = Invoke-Native { & gh workflow run anchors-merge-key-test.yml -R "$org/$($cfg.PlatformRepo)" } | Out-String
    if ($LASTEXITCODE -eq 0) { Write-Ok 'dispatched' }
    else { Write-Note "GitHub refused to start it. That is evidence too (merge keys rejected?): $($out.Trim())" }
}

@{ deployedAt = $started.ToUniversalTime().ToString('o'); org = $org; platformSha = $sha } |
    ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir 'deploy.json') -Encoding UTF8 -WhatIf:$false
Write-Host ''
Write-Host 'Done. Give the first runs ~3 minutes, then run: ./verify.ps1' -ForegroundColor Green
