<#
.SYNOPSIS
    T2·19 · brings release 2 (Step 3, straight to main) or release 3 (Step 7, as a pull request that names the incident) to production.
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidateSet('2', '3')] [string] $Version, [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab -Latch:$IUnderstandThisIsNotATestOrg; $repo = "repos/$($cfg.Full)"
if (-not $PSCmdlet.ShouldProcess($cfg.Full, "release $Version")) { return }
$since = (Get-Date).AddSeconds(-5)
if ($Version -eq '2') {
    Write-Step '3' 'Release 2: a price on every seat. The tests are green'
    Publish-Release $cfg '2' 'Show the price on every seat'
} else {
    Write-Step '7' 'Release 3: one call for all prices, as a pull request'
    $i = (Read-State $cfg 'respond.json').issue
    Publish-Release $cfg '3' 'One call for all prices, and a test that counts calls' 'fix/one-call'
    $pr = Invoke-GhApi -Method POST -Path "$repo/pulls" -Body @{ title = 'One call for all prices'; head = 'fix/one-call'; base = 'main'; body = "Fixes #$i`n`nOne page made 25 calls to the seat service. Now it makes 2, and a test counts them." }
    Write-Ok "pull request $($pr.number): Fixes #$i"
    $end = (Get-Date).AddMinutes(4); do { Start-Sleep -Seconds 4; $c = @((Invoke-GhApi -Path "$repo/commits/$($pr.head.sha)/check-runs").check_runs)[0] } until ($c.status -eq 'completed' -or (Get-Date) -gt $end)
    if ($c.conclusion -ne 'success') { throw "the test ended with '$($c.conclusion)'" }; Write-Ok 'test: green'
    $since = (Get-Date).AddSeconds(-5); $null = Invoke-GhApi -Method PUT -Path "$repo/pulls/$($pr.number)/merge" -Body @{ merge_method = 'squash' }; Write-Ok 'merged'
}
$run = Wait-Run -Repo $cfg.Full -Workflow 'deploy.yml' -Since $since
Get-Marks $cfg $run 'DEPLOYED' | ForEach-Object { Write-Ok $_ }
if ($run.conclusion -ne 'success') { throw "the deploy ended with '$($run.conclusion)'" }
Save-State $cfg "release-$Version.json" @{ version = $Version; at = Get-UtcNow; run = $run.id; pull = $pr.number }
