<#
.SYNOPSIS
    T2·12 · nothing here costs money. Stops the weekly scan. The free repo stays, unless you pass -DeleteRepo.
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
if ($PSCmdlet.ShouldProcess($repo, 'switch the codeql workflow off, so the weekly scan stops')) {
    $null = Invoke-GhApi -Method PUT -Path "repos/$repo/actions/workflows/codeql.yml/disable"; Write-Ok 'the weekly scan is off. The repo, its alerts and the gate stay.'
    Write-Note 'the gate now waits for a scan that never comes: enable the workflow again before you open a pull request'
}
