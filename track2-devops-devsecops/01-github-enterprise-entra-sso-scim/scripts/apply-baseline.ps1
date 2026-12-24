<#
.SYNOPSIS
    T2·01 Step 4 · sets the org's member privileges to the baseline in config.psd1. Snapshot first, one setting at a time.
.DESCRIPTION
    Snapshot: state/org-before.json (kept from the FIRST run, so teardown always returns to the original values).
    A setting your plan lacks is reported as NOT AVAILABLE and the run goes on. Needs: gh with scopes repo, admin:org.
.EXAMPLE
    ./apply-baseline.ps1 -WhatIf
    ./apply-baseline.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org

Write-Step '4' "Member privileges on $org"
$before = Invoke-GhApi -Path "orgs/$org"
$snap = Join-Path $cfg.StateDir 'org-before.json'
if (-not (Test-Path $snap) -and $PSCmdlet.ShouldProcess($snap, 'save the current settings')) {
    $s = [ordered]@{ taken = (Get-Date).ToString('o') }
    foreach ($k in $cfg.Baseline.Keys) { $s[$k] = $before.$k }
    $s | ConvertTo-Json | Set-Content -Path $snap -Encoding UTF8
    Write-Ok "snapshot saved: $snap"
}
$unavailable = @()
foreach ($k in ($cfg.Baseline.Keys | Sort-Object)) {
    $want = $cfg.Baseline[$k]
    if ("$($before.$k)" -eq "$want") { Write-Note "$k already '$want'"; continue }
    if (-not $PSCmdlet.ShouldProcess("$org · $k", "'$($before.$k)' -> '$want'")) { continue }
    try { $null = Invoke-GhApi -Method PATCH -Path "orgs/$org" -Body @{ $k = $want } }
    catch { Write-Warning "$k NOT AVAILABLE here: $($_.Exception.Message)"; $unavailable += $k; continue }
    $now = (Invoke-GhApi -Path "orgs/$org").$k          # GitHub can accept a PATCH and ignore a field: read it back
    if ("$now" -eq "$want") { Write-Ok "$k = $now" } else { Write-Warning "$k NOT AVAILABLE here: still '$now'"; $unavailable += $k }
}
if (-not $WhatIfPreference) {
    @{ applied = (Get-Date).ToString('o'); unavailable = @($unavailable) } | ConvertTo-Json |
        Set-Content -Path (Join-Path $cfg.StateDir 'baseline.json') -Encoding UTF8
}
