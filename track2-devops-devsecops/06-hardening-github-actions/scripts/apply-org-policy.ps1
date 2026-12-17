<#
.SYNOPSIS
    T2·06 · Steps 2, 4, 5, 6, 9 · sets the ORG-WIDE Actions policy, after saving a snapshot teardown.ps1 restores.
.DESCRIPTION
    Step 2  allowed actions = selected: GitHub-owned + your org's own (pattern <org>/*), plus a ! blocklist entry;
            require actions pinned to a full-length commit SHA (sha_pinning_required)
    Step 4  a "Require lockfile" policy targeting only the lab's callers (POST /orgs/{org}/actions/policies, P29)
    Step 5  default GITHUB_TOKEN = read; Actions can't approve pull requests
    Step 6  fork PR workflows need approval for all external contributors
    Step 9  self-hosted runners: none (the lab has no private repo that needs them)
    ORG-WIDE: while this is on, every workflow in the org that uses an action by tag and has no lockfile FAILS
    (including the T2·05 repos, if they are in the same org). Run teardown.ps1 to put the snapshot back.
    Needs: gh with scope admin:org (gh auth refresh -s admin:org).
.EXAMPLE
    ./apply-org-policy.ps1 -WhatIf
    ./apply-org-policy.ps1
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org

$snap = Join-Path $cfg.StateDir 'org-before.json'
if (Test-Path $snap) { Write-Note "keeping the FIRST snapshot $snap (taken before any lab change)" }
else {
    $s = Get-OrgSnapshot -Org $org
    if (-not $WhatIfPreference) { $s | ConvertTo-Json -Depth 10 | Set-Content $snap -Encoding UTF8; Write-Ok "snapshot saved: $snap" }
}

Write-Step '2' 'Allowed actions: selected + SHA pinning required'
if ($PSCmdlet.ShouldProcess($org, 'allowed_actions=selected, sha_pinning_required=true')) {
    $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions" `
        -Body @{ enabled_repositories = 'all'; allowed_actions = 'selected'; sha_pinning_required = $true }
    $patterns = @("$org/*") + @($cfg.BlockPatterns)
    try {
        $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions/selected-actions" `
            -Body @{ github_owned_allowed = $true; verified_allowed = $false; patterns_allowed = $patterns }
        Write-Ok "patterns: $($patterns -join ', ')"
    } catch {
        Write-Warning "The API refused the blocklist entry ($($_.Exception.Message.Split("`n")[0])). Allowing $org/* only;"
        Write-Warning 'add the ! entry by hand: Settings > Actions > General > Allow select actions (facts P9: CHECK).'
        $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions/selected-actions" `
            -Body @{ github_owned_allowed = $true; verified_allowed = $false; patterns_allowed = @("$org/*") }
    }
}

Write-Step '4' "Policy '$($cfg.PolicyName)': Require lockfile on $($cfg.PolicyRepos -join ', ')"
$existing = @((Invoke-GhApi -Path "orgs/$org/actions/policies?has_parents=false").policies | Where-Object name -eq $cfg.PolicyName)
if ($existing) { Write-Ok "already there (id $($existing[0].id))"; $policyId = $existing[0].id }
elseif ($PSCmdlet.ShouldProcess($org, "create policy $($cfg.PolicyName)")) {
    $p = Invoke-GhApi -Method POST -Path "orgs/$org/actions/policies" -Body @{
        name = $cfg.PolicyName; enforcement = 'active'
        conditions = @{ repository_name = @{ include = @($cfg.PolicyRepos); exclude = @(); protected = $false } }
        rules = @(@{ type = 'require_lockfile' })
    }
    $policyId = $p.id
    Write-Ok "created policy id $policyId"
}
if ($policyId -and -not $WhatIfPreference) { @{ id = $policyId } | ConvertTo-Json | Set-Content (Join-Path $cfg.StateDir 'org-policy.json') -Encoding UTF8 }

Write-Step '5' 'Default GITHUB_TOKEN read-only; Actions cannot approve PRs'
if ($PSCmdlet.ShouldProcess($org, 'default_workflow_permissions=read')) {
    $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions/workflow" `
        -Body @{ default_workflow_permissions = 'read'; can_approve_pull_request_reviews = $false }
    Write-Ok 'read / cannot approve'
}

Write-Step '6' "Fork PR approval: $($cfg.ForkApprovalPolicy)"
if ($PSCmdlet.ShouldProcess($org, "approval_policy=$($cfg.ForkApprovalPolicy)")) {
    $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions/fork-pr-contributor-approval" -Body @{ approval_policy = $cfg.ForkApprovalPolicy }
    Write-Ok $cfg.ForkApprovalPolicy
}

Write-Step '9' 'Self-hosted runners: none'
if ($PSCmdlet.ShouldProcess($org, 'self-hosted runners enabled_repositories=none')) {
    $null = Invoke-GhApi -Method PUT -Path "orgs/$org/actions/permissions/self-hosted-runners" -Body @{ enabled_repositories = 'none' }
    Write-Ok 'none'
}
Write-Host ''
Write-Host 'Next: ./break-it.ps1 again (the unlocked caller should now FAIL on the policy), then ./verify.ps1.' -ForegroundColor Cyan
