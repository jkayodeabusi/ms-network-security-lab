<#
.SYNOPSIS
    T2·03 · deletes the three lab repos (only if they carry the lab topic). The rest is by hand, listed at the end.
.DESCRIPTION
    Deleting a repo can't be undone; you're asked per repo (or -Force). Needs: gh with scopes repo, delete_repo
    (gh auth refresh -s delete_repo).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $Force, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'delete_repo')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
if ($Force) { $ConfirmPreference = 'None' }
foreach ($n in $cfg.LedgerRepo, $cfg.NotesRepo, $cfg.BotRepo) {
    if ((Get-LabRepo -Org $cfg.Org -Name $n -Topic $cfg.Topic) -and $PSCmdlet.ShouldProcess("$($cfg.Org)/$n", 'DELETE repository (cannot be undone)')) {
        $null = Invoke-GhApi -Method DELETE -Path "repos/$($cfg.Org)/$n"; Write-Ok "deleted $n"
    }
}
Write-Host @"

By hand:
  1. Delete the throwaway classic token: your Settings > Developer settings > Personal access tokens > Tokens (classic).
     If you set it as a variable, clear it:  Remove-Item Env:T203_LEAKED_PAT
  2. Delete the app: org Settings > Developer settings > Registered GitHub Apps > Edit > Advanced > Delete GitHub App.
  3. Put the org's personal access token settings back if you changed them (guide G2 has you note the old values).
"@
