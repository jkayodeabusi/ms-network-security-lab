<#
.SYNOPSIS
    T2·01 · puts the org's member privileges back from state/org-before.json and reads them back.
.DESCRIPTION
    This lab creates no repos. Outside GitHub, remove by hand what you added by hand:
      Azure:  az group delete -n <the resource group you used for bicep/>   (Event Hubs bills by the hour)
      GitHub: delete the audit log stream BEFORE the event hub, or GitHub emails you about a failing stream
      Entra:  stop provisioning, then delete the enterprise app, only if the GHEC trial is going away
.EXAMPLE
    ./teardown.ps1 -WhatIf
    ./teardown.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $snap = Join-Path $cfg.StateDir 'org-before.json'
if (-not (Test-Path $snap)) { Write-Note 'no snapshot: apply-baseline.ps1 never changed the org'; return }
$s = Get-Content $snap -Raw | ConvertFrom-Json; $now = Invoke-GhApi -Path "orgs/$org"; $bad = 0
foreach ($p in ($s.PSObject.Properties | Where-Object { $_.Name -ne 'taken' -and $null -ne $_.Value })) {
    if ("$($now.($p.Name))" -eq "$($p.Value)") { continue }
    if (-not $PSCmdlet.ShouldProcess("$org · $($p.Name)", "back to '$($p.Value)'")) { continue }
    try { $null = Invoke-GhApi -Method PATCH -Path "orgs/$org" -Body @{ $p.Name = $p.Value } } catch { Write-Warning $_.Exception.Message }
    $r = (Invoke-GhApi -Path "orgs/$org").($p.Name)
    if ("$r" -eq "$($p.Value)") { Write-Ok "$($p.Name) = $r" } else { $bad++; Write-Warning "$($p.Name) is '$r', wanted '$($p.Value)'" }
}
if ($WhatIfPreference) { return }
if ($bad) { Write-Warning "$bad setting(s) not restored; the snapshot is kept at $snap"; exit 1 }
Move-Item $snap (Join-Path $cfg.StateDir ("org-before-restored-{0:yyyyMMdd-HHmm}.json" -f (Get-Date)))
Remove-Item (Join-Path $cfg.StateDir 'baseline.json') -ErrorAction SilentlyContinue
Write-Ok "org settings restored (snapshot $($s.taken))"
