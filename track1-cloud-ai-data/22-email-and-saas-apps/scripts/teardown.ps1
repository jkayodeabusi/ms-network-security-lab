<#
.SYNOPSIS
    T1·22 · Removes what deploy.ps1 made, and puts the whole-tenant settings back. Then reads the tenant back.

.DESCRIPTION
    Only touches objects with this lab's exact names. Capture screenshots and evidence first.
    Portal-only items (snapshot report, app tags, session policy, Teams external access) are listed at the end.
#>
[CmdletBinding(SupportsShouldProcess)]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg

Write-Step 9 'Conditional Access policy'
$ca = Get-LabCa; if ($ca) { Invoke-Graph -Method DELETE -Path "v1.0/identity/conditionalAccess/policies/$($ca.id)" -What $script:CaName | Out-Null }

Write-Step 6 'Whole-tenant settings, back to what they were'
if (Test-Path $script:Snapshot) {
    $was = Get-Content $script:Snapshot -Raw | ConvertFrom-Json
    Invoke-Graph -Method PATCH -Path 'v1.0/admin/sharepoint/settings' -What "sharing = $($was.sharingCapability)" -Body @{ sharingCapability = $was.sharingCapability } | Out-Null
    Invoke-Graph -Method PATCH -Path 'v1.0/policies/authorizationPolicy' -What "guest invites = $($was.allowInvitesFrom)" -Body @{ allowInvitesFrom = $was.allowInvitesFrom } | Out-Null
    if (-not $WhatIfPreference) { Remove-Item $script:Snapshot }
} else { Write-Host '  nothing to put back: -Enforce was never used' }

Write-Step 5 'Practice phish'
foreach ($s in Get-LabSimulations) {
    # Microsoft refuses to delete a running simulation, and Graph can't cancel one. Seen live 2026-12-30.
    if ($s.status -eq 'running') { Write-Portal 'the simulation is still running. Cancel it: Attack simulation training > Simulations > three dots > Cancel Simulation. Then run teardown.ps1 again.' }
    else { Invoke-Graph -Method DELETE -Path "v1.0/security/attackSimulation/simulations/$($s.id)" -What $script:SimName | Out-Null }
}

$mail = Invoke-MailPart -Do Remove

Write-Host "`n# Test people" -ForegroundColor Cyan
foreach ($p in Get-LabPeople) { $u = Get-UserByUpn (Get-Upn $p); if ($u) { Invoke-Graph -Method DELETE -Path "v1.0/users/$($u.id)" -What "test user $($p.Alias)" | Out-Null } }

if (-not $WhatIfPreference) {
    Write-Host "`n# Read back" -ForegroundColor Cyan
    $left = @()
    if ($mail.phish) { $left += $script:PhishName }; if ($mail.links) { $left += $script:LinksName }; if ($mail.files) { $left += $script:FilesName }
    $left += @($mail.groups | Where-Object { $_ })
    foreach ($p in Get-LabPeople) { if (Get-UserByUpn (Get-Upn $p)) { $left += $p.Alias } }
    if (Get-LabCa) { $left += $script:CaName }
    if (@(Get-LabSimulations).Count) { $left += $script:SimName }
    if ($left) { Write-Warning "Still there: $($left -join ', '). Deletes can take a few minutes. Run teardown.ps1 again." } else { Write-Host '  nothing left' -ForegroundColor Green }
}
Write-Portal 'delete the snapshot report, clear the app tags, delete the session policy, and put Teams external access back (guide, last section).'
