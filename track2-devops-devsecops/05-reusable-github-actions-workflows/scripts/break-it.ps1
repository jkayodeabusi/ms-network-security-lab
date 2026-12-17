<#
.SYNOPSIS
    T2·05 · Break-it: one caller on @main, one breaking change on platform main. Then -Restore.
.DESCRIPTION
    -Break    1. orders-api's caller switches from @v1 to @main (the one-line diff on camera)
              2. platform-workflows main renames the input node-versions → node-matrix (a "reasonable" change)
              3. both callers run: orders-api (@main) FAILS, payments-api (@v1) stays GREEN
    -Restore  reverts the platform change on main and puts orders-api back on @v1. verify.ps1 is PASS again.
    Only touches the lab repos (topic-checked). Test org only.
#>
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Break')]
param(
    [Parameter(ParameterSetName = 'Break')] [switch] $Break,
    [Parameter(ParameterSetName = 'Restore', Mandatory)] [switch] $Restore,
    [switch] $IUnderstandThisIsNotATestOrg
)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $plat = "$org/$($cfg.PlatformRepo)"
$orders = "$org/$($cfg.ServiceRepos[0])"; $payments = "$org/$($cfg.ServiceRepos[1])"
foreach ($r in @($cfg.PlatformRepo) + $cfg.ServiceRepos) { $null = Get-LabRepo -Org $org -Name $r -Topic $cfg.Topic }

function Set-RepoFile([string] $Repo, [string] $Path, [scriptblock] $Edit, [string] $Message) {
    $b = Invoke-GhApi -Path "repos/$Repo/contents/$Path"
    $old = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($b.content -replace '\s', '')))
    $new = & $Edit $old
    if ($new -eq $old) { Write-Note "$Repo/$Path already in that state"; return }
    if ($PSCmdlet.ShouldProcess("$Repo/$Path", $Message)) {
        $null = Invoke-GhApi -Method PUT -Path "repos/$Repo/contents/$Path" -Body @{
            message = $Message; sha = $b.sha; content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($new)) }
        Write-Ok "$Repo/$Path · $Message"
    }
}

$wf = '.github/workflows/build-service.yml'
$start = Get-Date
if ($Restore) {
    Write-Step 'R' 'Restore: revert the input rename on platform main, put orders-api back on the tag'
    Set-RepoFile $plat $wf { param($t) $t.Replace('      node-matrix:', '      node-versions:').Replace('inputs.node-matrix', 'inputs.node-versions') } 'Revert: rename node-matrix back to node-versions'
    Set-RepoFile $orders '.github/workflows/ci.yml' { param($t) $t -replace 'build-service\.yml@main', "build-service.yml@$($cfg.ReleaseTag)" } "Pin the platform workflow to $($cfg.ReleaseTag) again"
    Write-Host 'Restored. Wait for the orders-api run, then: ./verify.ps1' -ForegroundColor Green
    return
}

Write-Step 'B1' "orders-api: @$($cfg.ReleaseTag) → @main (the one-line diff)"
Set-RepoFile $orders '.github/workflows/ci.yml' { param($t) $t -replace "build-service\.yml@$([regex]::Escape($cfg.ReleaseTag))\b", 'build-service.yml@main' } 'Always use the latest platform workflow (@main)'

Write-Step 'B2' 'platform main: rename input node-versions → node-matrix (no new tag)'
Set-RepoFile $plat $wf { param($t) $t.Replace('      node-versions:', '      node-matrix:').Replace('inputs.node-versions', 'inputs.node-matrix') } 'Rename input node-versions to node-matrix'

Write-Step 'B3' 'Run both callers and compare'
foreach ($r in @($orders, $payments)) {
    if ($PSCmdlet.ShouldProcess($r, 'dispatch ci.yml')) { Invoke-Native { & gh workflow run ci.yml -R $r } | Out-Null }
}
if ($WhatIfPreference) { return }
Start-Sleep -Seconds 15
foreach ($r in @($orders, $payments)) {
    $run = Wait-Run -Repo $r -Workflow 'ci.yml' -Since $start -TimeoutSeconds $cfg.RunTimeoutSeconds
    $c = if ($run) { $run.conclusion } else { 'no run' }
    $color = if ($c -eq 'success') { 'Green' } else { 'Red' }
    Write-Host ("  {0,-40} {1}  {2}" -f $r, $c, $(if ($run) { $run.html_url })) -ForegroundColor $color
}
Write-Host ''
Write-Host 'Expected: orders-api (@main) failure with an input error · payments-api (@v1) success. Restore with: ./break-it.ps1 -Restore' -ForegroundColor Yellow
