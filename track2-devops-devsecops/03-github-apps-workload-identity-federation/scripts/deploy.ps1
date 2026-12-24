<#
.SYNOPSIS
    T2·03 Steps 3 and 5 · creates the three private lab repos and stores the app's client ID as a variable.
.DESCRIPTION
    Run it once before guide G4 (the app needs the repos to exist), and again after you put AppClientId in
    config.local.psd1. No secret is created or read. Needs: gh with scopes repo, workflow, admin:org.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $src = Join-Path (Split-Path -Parent $PSScriptRoot) 'repos'

Write-Step '3' "Private lab repos in $org"
foreach ($n in $cfg.LedgerRepo, $cfg.NotesRepo, $cfg.BotRepo) {
    if (Get-LabRepo -Org $org -Name $n -Topic $cfg.Topic) { Write-Note "$n exists"; continue }
    $null = Publish-LabRepo -Org $org -Name $n -SourceDir (Join-Path $src $n) -Topic $cfg.Topic -Visibility private
}
if (-not $cfg.AppClientId) { Write-Host "`nNext: create the app (guide G4), then put AppClientId in config.local.psd1 and run this again."; return }

Write-Step '5' "Variable APP_CLIENT_ID on $($cfg.BotRepo)"
$repo = "$org/$($cfg.BotRepo)"; $b = @{ name = 'APP_CLIENT_ID'; value = $cfg.AppClientId }
if ($PSCmdlet.ShouldProcess($repo, 'set variable APP_CLIENT_ID')) {
    if (Invoke-GhApi -Path "repos/$repo/actions/variables/APP_CLIENT_ID" -AllowNotFound) { $null = Invoke-GhApi -Method PATCH -Path "repos/$repo/actions/variables/APP_CLIENT_ID" -Body $b }
    else { $null = Invoke-GhApi -Method POST -Path "repos/$repo/actions/variables" -Body $b }
    Write-Ok 'APP_CLIENT_ID set (an identifier, not a secret)'
}
