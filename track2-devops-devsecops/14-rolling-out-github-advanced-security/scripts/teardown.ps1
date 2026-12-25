<#
.SYNOPSIS
    T2·14 · nothing here costs money. Takes the role away, stops the weekly scans and the helper. The free repos and teams stay.
.DESCRIPTION
    The configuration is detached first, because it is enforced. Then default setup is switched off, so no scan runs every week.
    The two configurations stay in the org, attached to nothing.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $org = $cfg.Org
if (-not $PSCmdlet.ShouldProcess("$($cfg.Repos.Count) repos and the team $($cfg.SecurityTeam)", 'remove the role, detach the configuration, stop the scans')) { return }
$role = @((Invoke-GhApi -Path "orgs/$org/organization-roles").roles | Where-Object name -eq 'security_manager')[0]
$null = Invoke-GhApi -Method DELETE -Path "orgs/$org/organization-roles/teams/$($cfg.SecurityTeam)/$($role.id)"; Write-Ok "$($cfg.SecurityTeam) is a normal team again"
$ids = @($cfg.Repos | ForEach-Object { (Invoke-GhApi -Path "repos/$org/$_").id })
$null = Invoke-GhApi -Method DELETE -Path "orgs/$org/code-security/configurations/detach" -Body @{ selected_repository_ids = $ids }; Start-Sleep -Seconds 5; Write-Ok 'configuration detached. The repos keep their settings'
foreach ($r in $cfg.Repos) {
    $w = Invoke-GhApi -Path "repos/$org/$r/actions/workflows/tidy-alerts.yml" -AllowNotFound
    if ($w -and $w.state -eq 'active') { $null = Invoke-GhApi -Method PUT -Path "repos/$org/$r/actions/workflows/tidy-alerts.yml/disable" }
    if ((Invoke-GhApi -Path "repos/$org/$r/code-scanning/default-setup").state -eq 'configured') { $null = Invoke-GhApi -Method PATCH -Path "repos/$org/$r/code-scanning/default-setup" -Body @{ state = 'not-configured' } }
}
foreach ($r in $cfg.Repos) { Write-Host ("  {0,-24} default setup: {1}" -f $r, (Invoke-GhApi -Path "repos/$org/$r/code-scanning/default-setup").state) }
Write-Note "the gate stays and now waits for a scan. Before you open a pull request: ./deploy.ps1, then ./scan.ps1"
