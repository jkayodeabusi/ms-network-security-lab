<#
.SYNOPSIS
    T2·13 · nothing here costs money. Archives the free repo, so Dependabot stops working on it. Nothing is deleted, unless you pass -DeleteRepo.
.DESCRIPTION
    Take your screenshots first. An archived repo is read-only. Undo it in Settings > General > Unarchive.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $DeleteRepo, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $repo = $cfg.Full
if ($DeleteRepo) {
    Assert-Gh -Scopes @('delete_repo')
    if ($PSCmdlet.ShouldProcess($repo, 'DELETE the repository and its alerts (cannot be undone)')) { $null = Invoke-GhApi -Method DELETE -Path "repos/$repo"; Write-Ok "deleted $repo" }
    return
}
if ($PSCmdlet.ShouldProcess($repo, 'archive it (read-only, can be undone)')) { $null = Invoke-GhApi -Method PATCH -Path "repos/$repo" -Body @{ archived = $true }; Write-Ok "$repo is archived. Dependabot has stopped" }
