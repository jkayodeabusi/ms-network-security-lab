<#
.SYNOPSIS
    T2·11 · stops anything paid. The lab repo is free and stays, unless you pass -DeleteRepo.
.DESCRIPTION
    If you used enable-secret-protection.ps1 -Enable, this turns Secret Protection off for the lab repo and deletes the configuration.
    GitHub bills for the rest of the current month.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $DeleteRepo, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.Repo)"
if (-not (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic)) { Write-Note 'no lab repo'; return }
$paid = Read-State $cfg 'paid.json'
if (-not $paid) { Write-Ok 'nothing paid was turned on' }
elseif ($PSCmdlet.ShouldProcess($repo, 'turn off paid Secret Protection and delete its configuration')) {
    # Turning the features off in the configuration reaches the repo it's attached to. Then the configuration can go.
    $c = "orgs/$($cfg.Org)/code-security/configurations/$($paid.configurationId)"; $off = 'disabled'
    $null = Invoke-GhApi -Method PATCH -Path $c -Body @{ secret_protection = $off; secret_scanning_validity_checks = $off; secret_scanning_non_provider_patterns = $off; secret_scanning_generic_secrets = $off; secret_scanning_delegated_bypass = $off; secret_scanning_delegated_alert_dismissal = $off }
    $null = Invoke-GhApi -Method DELETE -Path $c
    Remove-Item (Join-Path $cfg.StateDir 'paid.json'); Write-Ok 'turned off. Check it yourself in Billing and licensing: this script has never been run on a paid plan.'
}
if ($DeleteRepo) {
    Assert-Gh -Scopes @('delete_repo')
    if ($PSCmdlet.ShouldProcess($repo, 'DELETE the repository and its alerts (cannot be undone)')) { $null = Invoke-GhApi -Method DELETE -Path "repos/$repo"; Write-Ok "deleted $repo" }
} else { Write-Note 'the lab repo stays: a public repo costs nothing, and its keys open nothing' }
