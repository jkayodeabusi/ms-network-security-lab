<#
.SYNOPSIS
    T2·15 Step 1 · three repos, two running apps, one registry, CodeQL on all three.
.DESCRIPTION
    COST: a Basic container registry, about 0.17 USD a day. The two small apps fit in the monthly free grant of Container Apps for about four
    days. Run teardown.ps1 when you're done. Registers Microsoft.Security: that turns on the FREE part of Defender for Cloud only.
    Needs: gh with scopes repo, workflow, admin:org. Azure CLI, Owner of a TEST subscription.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg -NewRepos; $org = $cfg.Org

Write-Step '1a' 'Three public repos, each with a team that owns it'
foreach ($r in $cfg.Repos) {
    $team = Get-Owner $r
    if (-not (Invoke-GhApi -Path "orgs/$org/teams/$team" -AllowNotFound) -and $PSCmdlet.ShouldProcess($team, 'create the team')) { $null = Invoke-GhApi -Method POST -Path "orgs/$org/teams" -Body @{ name = $team; privacy = 'closed'; description = 'ms-network-security-lab T2-15 (safe to delete)' } }
    $null = Publish-LabRepo -Org $org -Name $r -SourceDir (Join-Path $LabRoot "repos\$r") -Topic $cfg.Topic -Visibility public -Message 'First version' -BeforeCommit { $f = Join-Path (Get-Location).Path '.github\CODEOWNERS'; [IO.File]::WriteAllText($f, [IO.File]::ReadAllText($f).Replace('__ORG__', $cfg.Org)) }
    if ($PSCmdlet.ShouldProcess($r, "write access for $team, CodeQL default setup on")) {
        $null = Invoke-GhApi -Method PUT -Path "orgs/$org/teams/$team/repos/$org/$r" -Body @{ permission = 'push' }
        # Name the languages. In a repo that is seconds old, GitHub had only noticed the workflow files, and never scanned the app (seen live 2026-12-24)
        $d = Invoke-GhApi -Path "repos/$org/$r/code-scanning/default-setup"
        if ($d.state -ne 'configured' -or -not ($d.languages -match 'javascript')) { $null = Invoke-GhApi -Method PATCH -Path "repos/$org/$r/code-scanning/default-setup" -Body @{ state = 'configured'; languages = @('actions', 'javascript-typescript') } }
    }
}
if (-not $PSCmdlet.ShouldProcess("$($cfg.ResourceGroup) in $($cfg.Location)", 'deploy bicep/main.bicep, then build and run both apps')) { return }

Write-Step '1b' 'Azure: a registry, two apps, and one build identity per app'
foreach ($p in 'Microsoft.Security', 'Microsoft.ContainerRegistry', 'Microsoft.App', 'Microsoft.ManagedIdentity') { $null = Invoke-Az @('provider', 'register', '--namespace', $p, '--wait') }
# A push starts a build by itself. Two changes to one app at the same time: the second one is refused (seen live 2026-12-24)
foreach ($r in $cfg.Ships) { $null = Wait-For -Minutes 15 -What "the build of $r" -Test { -not @((Invoke-GhApi -Path "repos/$org/$r/actions/workflows/ship.yml/runs?per_page=5").workflow_runs | Where-Object { $_.status -ne 'completed' }) } }
$now = @{}   # keep what runs today when this script runs a second time
if (Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup)) { foreach ($a in @(Invoke-Az @('containerapp', 'list', '-g', $cfg.ResourceGroup) | ForEach-Object { $_ })) { $i = $a.properties.template.containers[0].image; if ($i -match 'azurecr\.io') { $now[$a.name] = $i } } }
$o = (Invoke-Az @('deployment', 'sub', 'create', '--name', 't215', '--location', $cfg.Location, '--template-file', (Join-Path $LabRoot 'bicep\main.bicep'), '--parameters', "location=$($cfg.Location)", "resourceGroupName=$($cfg.ResourceGroup)",
        "watchSubject=$(Get-GitHubSubjectPrefix -Org $org -Repo 'quillon-watch'):ref:refs/heads/main", "subtitlesSubject=$(Get-GitHubSubjectPrefix -Org $org -Repo 'quillon-subtitles'):ref:refs/heads/main",
        "watchImage=$($now['quillon-watch'])", "subtitlesImage=$($now['quillon-subtitles'])")).properties.outputs
Write-Ok 'registry, environment and two apps are there. One is on the internet, one is not'

Write-Step '1c' 'Build both, label them, run them'
$ids = @{ 'quillon-watch' = $o.watchClientId.value; 'quillon-subtitles' = $o.subtitlesClientId.value }
$since = (Get-Date).AddSeconds(-5); $apps = @(Get-Running $cfg)
$todo = @($cfg.Ships | Where-Object { $r = $_; -not ($apps | Where-Object { $_.app -eq $r -and $_.commit -eq (Invoke-GhApi -Path "repos/$org/$r/commits/main").sha }) })
foreach ($r in $cfg.Ships) {
    foreach ($s in @('AZURE_CLIENT_ID', $ids[$r]), @('AZURE_TENANT_ID', $o.tenantId.value), @('AZURE_SUBSCRIPTION_ID', $cfg.SubscriptionId)) { $v = $s[1]; $null = Invoke-Native { $v | & gh secret set $s[0] -R "$org/$r" }; if ($LASTEXITCODE -ne 0) { throw "gh secret set $($s[0]) failed" } }
    foreach ($s in @('REGISTRY', $o.registryName.value), @('RESOURCE_GROUP', $cfg.ResourceGroup)) { $null = Invoke-Native { & gh variable set $s[0] -R "$org/$r" --body $s[1] }; if ($LASTEXITCODE -ne 0) { throw "gh variable set $($s[0]) failed" } }
    if ($todo -contains $r) { $null = Invoke-GhApi -Method POST -Path "repos/$org/$r/actions/workflows/ship.yml/dispatches" -Body @{ ref = 'main' } } else { Write-Note "$r already runs the newest commit" }
}
foreach ($r in $todo) {
    $run = Wait-Run -Repo "$org/$r" -Workflow 'ship.yml' -Since $since -TimeoutSeconds 900
    if (-not $run -or $run.conclusion -ne 'success') { throw "$r didn't ship. Look at the run on GitHub, then run this again." }
    Write-Ok "$r is built and running"
}
Write-Step '1d' 'The first scan of all three'
foreach ($r in $cfg.Repos) { Wait-Scan $cfg $r 'refs/heads/main' (Invoke-GhApi -Path "repos/$org/$r/commits/main").sha; Write-Ok "$r is scanned" }
Write-Host "`nNext: ./connect.ps1, and ./map.ps1"
