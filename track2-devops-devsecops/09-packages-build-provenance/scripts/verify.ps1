<#
.SYNOPSIS
    T2·09 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
$null = Assert-AzLab -Config $cfg; Assert-AdoLab -Config $cfg
$T = New-ResultTable; $feeds = "https://feeds.dev.azure.com/$($cfg.AdoOrg)/_apis/packaging/feeds/$($cfg.Feed)"
function Read-State([string] $n) { $f = Join-Path $cfg.StateDir $n; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

$feed = Invoke-Ado "${feeds}?api-version=7.1" -AllowNotFound
if (-not $feed) { Add-Result $T '1' 'the feed' 'SKIP' 'run deploy.ps1' }
else {
    Add-Bool '1' 'one public source, npmjs, only through the feed' (@($feed.upstreamSources).Count -eq 1 -and $feed.upstreamSources[0].location -like 'https://registry.npmjs.org*')
    $rel = (Invoke-Ado "$feeds/views?api-version=7.1").value | Where-Object name -eq $cfg.View
    $got = @((Invoke-Ado "$feeds/packages?api-version=7.1&protocolType=npm&includeAllVersions=true").value | ForEach-Object { $p = $_; $p.versions | Where-Object { @($_.views | ForEach-Object name) -contains $rel.name } | ForEach-Object { "$($p.name)@$($_.version)" } } | Sort-Object)
    $want = @(@($cfg.Approved | ForEach-Object { "$($_.Name)@$($_.Version)" }) + '@orrin/dose-units@1.2.0' | Sort-Object)
    Add-Bool '2' "the $($cfg.View) view holds the approved list and nothing else" (($got -join ',') -eq ($want -join ',')) ($got -join ', ')
    $id = Read-State 'identity.json'
    $role = @((Invoke-Ado "$feeds/permissions?api-version=7.1").value | Where-Object { $id -and $_.identityDescriptor -eq $id.identityDescriptor } | ForEach-Object role)
    Add-Bool '3' 'the build is Feed Reader, so it cannot let packages in' ($role.Count -eq 1 -and $role[0] -eq 'reader') ($role -join ', ')
}
foreach ($r in $cfg.ToolsRepo, $cfg.AppRepo) { Add-Bool '4' "${r}: releases are immutable" ((Invoke-GhApi -Path "repos/$($cfg.Org)/$r/immutable-releases" -AllowNotFound).enabled -eq $true) }
$m = Read-State 'moves.json'
if (-not $m) { Add-Result $T '4-8' 'the moves' 'SKIP' 'run-moves.ps1 not run' }
else {
    Add-Bool '4' 'trusted build: signed and released' (@($m.release.marks) -contains 'T209-RELEASED' -and $m.immutable) $m.version
    Add-Bool '5' 'proven build: deployed' (@($m.deploy.marks) -contains 'T209-DEPLOYED')
    Add-Bool '6' 'one byte changed: refused' (@($m.tamper.marks) -contains 'T209-DEPLOY-REFUSED' -and @($m.tamper.marks) -notcontains 'T209-DEPLOYED')
    Add-Bool '7' 'side door: passes the repo check, fails the workflow check' (@($m.sideDoor.marks) -contains 'T209-REPO-CHECK-PASSED' -and @($m.sideDoor.marks) -contains 'T209-SIDE-DOOR-REFUSED')
    Add-Bool '8' 'the whole feed, without the list: a Reader still cannot bring it in' (@($m.suggestion.marks) -contains 'T209-READER-REFUSED')
    Add-Bool '8' 'unapproved package: refused, approved one: fine' (@($m.suggestion.marks) -contains 'T209-PACKAGE-REFUSED' -and @($m.suggestion.marks) -contains 'T209-APPROVED-PACKAGE-OK')
}
$open = Read-State 'break-it-Open.json'; $back = Read-State 'break-it-Restore.json'
if (-not $open) { Add-Result $T '9' 'break-it' 'SKIP' 'break-it.ps1 not run' }
else {
    Add-Bool '9' 'one line in .npmrc: the package got in' $open.asExpected
    Add-Bool '9' 'line restored: refused again' $back.asExpected $(if (-not $back) { 'RESTORE IT NOW: break-it.ps1 -Phase Restore' })
}
exit (Show-Results $T -SavePath (Join-Path $cfg.StateDir 'verify.txt'))
