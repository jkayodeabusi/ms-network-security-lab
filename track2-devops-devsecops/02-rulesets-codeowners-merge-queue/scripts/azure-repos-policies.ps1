<#
.SYNOPSIS
    T2·02 Step 10 · the same floor for a legacy Azure Repos branch: reviewers, comments, squash only, build validation.
.DESCRIPTION
    Creates blocking branch policies with `az repos policy`. It doesn't touch permissions: check by hand who has
    "Bypass policies when pushing" and "Force push" on the branch (guide G10).
    Needs: Azure CLI with the azure-devops extension, signed in; permission "Edit policies" on the repo.
.EXAMPLE
    ./azure-repos-policies.ps1 -Organization https://dev.azure.com/<org> -Project <project> -Repository <repo> -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [string] $Organization, [Parameter(Mandatory)] [string] $Project, [Parameter(Mandatory)] [string] $Repository,
      [string] $Branch = 'main', [int] $BuildDefinitionId)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$scope = @('--organization', $Organization, '--project', $Project)
$id = (Invoke-Native { & az repos show --repository $Repository @scope --query id -o tsv } | Select-Object -Last 1)
if ($LASTEXITCODE -ne 0) { throw "Could not read $Repository. Run: az login, and az extension add --name azure-devops" }
$on = @('--branch', $Branch, '--repository-id', "$id".Trim(), '--blocking', 'true', '--enabled', 'true') + $scope
$have = @((Invoke-Native { & az repos policy list --repository-id "$id".Trim() --branch $Branch @scope -o json } | Out-String | ConvertFrom-Json) | ForEach-Object { $_.type.displayName })
$want = @(
    @{ Name = 'Minimum number of reviewers'; Args = @('approver-count', 'create', '--minimum-approver-count', '1', '--creator-vote-counts', 'false', '--allow-downvotes', 'false', '--reset-on-source-push', 'true') }
    @{ Name = 'Comment requirements';        Args = @('comment-required', 'create') }
    @{ Name = 'Require a merge strategy';    Args = @('merge-strategy', 'create', '--allow-squash', 'true') }
)
if ($BuildDefinitionId) { $want += @{ Name = 'Build'; Args = @('build', 'create', '--build-definition-id', "$BuildDefinitionId", '--display-name', 'test', '--manual-queue-only', 'false', '--queue-on-source-update-only', 'true', '--valid-duration', '720') } }
foreach ($p in $want) {
    if ($have -contains $p.Name) { Write-Note "$($p.Name): already set, check its values in the portal"; continue }
    if (-not $PSCmdlet.ShouldProcess("$Repository/$Branch", "create policy '$($p.Name)'")) { continue }
    $a = $p.Args; $out = Invoke-Native { & az repos policy @a @on -o none }
    if ($LASTEXITCODE -ne 0) { throw "$($p.Name) failed: $out" }
    Write-Ok $p.Name
}
