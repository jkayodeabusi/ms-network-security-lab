<#
.SYNOPSIS
    T2·03 Step 1 · read-only: every standing credential the org can show you. Names and counts only, never values.
.DESCRIPTION
    Installed GitHub Apps and what they may do, deploy keys, secrets whose NAME looks like a token, the default
    GITHUB_TOKEN permission, and (GHEC with SAML) tokens authorized through SSO. Personal access tokens themselves can
    only be listed on the settings page or by a GitHub App (facts P7). Needs: gh with scopes repo, admin:org.
#>
[CmdletBinding()]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $T = New-ResultTable; $like = 'PAT|TOKEN|GITHUB_KEY|PRIVATE_KEY'

Write-Step '1' "Standing credentials in $org (read-only)"
foreach ($i in @((Invoke-GhApi -Path "orgs/$org/installations?per_page=100").installations | Where-Object { $_ })) {
    $w = @($i.permissions.PSObject.Properties | Where-Object { $_.Value -in 'write', 'admin' } | ForEach-Object { "$($_.Name):$($_.Value)" })
    Add-Result $T '1' "app: $($i.app_slug)" 'INFO' "$($i.repository_selection) repos; $(if ($w) { $w -join ', ' } else { 'read only' })"
}
$names = @((Invoke-GhApi -Path "orgs/$org/actions/secrets?per_page=100").secrets | Where-Object { $_.name -match $like } | ForEach-Object { "org/$($_.name)" })
$keys = 0
foreach ($r in @(Invoke-GhApi -Path "orgs/$org/repos?per_page=100" -Paginate | ForEach-Object { $_ })) {
    $names += @((Invoke-GhApi -Path "repos/$($r.full_name)/actions/secrets?per_page=100").secrets | Where-Object { $_.name -match $like } | ForEach-Object { "$($r.name)/$($_.name)" })
    $keys += @(Invoke-GhApi -Path "repos/$($r.full_name)/keys" | ForEach-Object { $_ }).Count
}
Add-Result $T '1' 'secrets that look like tokens' 'INFO' "$($names.Count): $(($names | Select-Object -First 8) -join ', ')"
Add-Result $T '1' 'deploy keys' 'INFO' "$keys"
$wf = Invoke-GhApi -Path "orgs/$org/actions/permissions/workflow"
Add-Result $T '1' 'default GITHUB_TOKEN' 'INFO' "$($wf.default_workflow_permissions) (T2·06 sets it to read)"
$auth = $null; try { $auth = @(Invoke-GhApi -Path "orgs/$org/credential-authorizations?per_page=100" -Paginate | ForEach-Object { $_ }) } catch { }
if ($null -eq $auth) { Add-Result $T '1' 'tokens authorized through SSO' 'SKIP' 'needs GHEC with SAML SSO on the org' }
else { foreach ($g in ($auth | Group-Object credential_type)) { Add-Result $T '1' "authorized: $($g.Name)" 'INFO' "$($g.Count)" } }
$null = Show-Results $T (Join-Path $cfg.StateDir 'inventory.txt')
