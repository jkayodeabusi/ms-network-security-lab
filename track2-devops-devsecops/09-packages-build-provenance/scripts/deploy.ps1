<#
.SYNOPSIS
    T2·09 Steps 1 to 4 · the feed and its approved list, the build's identity, the trusted build, the product repo.
.DESCRIPTION
    Free: the first 2 GiB of Azure Artifacts, a managed identity, public GitHub repos.
    PUBLIC RECORD: signed statements from public repos go into Sigstore's public transparency log, with your org and repo name.
    They can't be removed from there. Use a test org whose name you don't mind showing.
    Needs: gh with scopes repo, workflow. Azure CLI, Owner of a TEST subscription and Project Collection Administrator of a TEST Azure
    DevOps org in the same tenant. Node.js 24.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$null = Assert-AzLab -Config $cfg; Assert-AdoLab -Config $cfg
$org = $cfg.Org; $root = Split-Path -Parent $PSScriptRoot; $app = "$org/$($cfg.AppRepo)"; $tools = "$org/$($cfg.ToolsRepo)"
$feeds = "https://feeds.dev.azure.com/$($cfg.AdoOrg)/_apis/packaging/feeds"

Write-Step '1' "The feed $($cfg.Feed): one upstream (npmjs) and a $($cfg.View) view"
$feed = Invoke-Ado "$feeds/$($cfg.Feed)?api-version=7.1" -AllowNotFound
if (-not $feed -and $PSCmdlet.ShouldProcess($cfg.Feed, 'create the feed')) {
    $feed = Invoke-Ado "${feeds}?api-version=7.1" -Method post -Body @{
        name = $cfg.Feed; description = 'ms-network-security-lab T2·09 (safe to delete)'; upstreamEnabled = $true; hideDeletedPackageVersions = $true
        upstreamSources = @(@{ name = 'npmjs'; protocol = 'npm'; location = 'https://registry.npmjs.org/'; upstreamSourceType = 'public' })
    }
    # A new feed isn't readable at once: the first read, a second later, can answer "doesn't exist"
    for ($i = 1; -not ($v = Invoke-Ado "$feeds/$($cfg.Feed)/views?api-version=7.1" -AllowNotFound); $i++) { if ($i -ge 12) { throw 'The new feed is still not readable. Run this again.' }; Start-Sleep -Seconds 5 }
    $views = @($v.value | ForEach-Object name)
    if ($views -notcontains $cfg.View) { $null = Invoke-Ado "$feeds/$($cfg.Feed)/views?api-version=7.1" -Method post -Body @{ name = $cfg.View; type = 'release'; visibility = 'collection' } }
    Write-Ok 'feed ready'
}

Write-Step '2' 'The approved list: one public package, one of our own'
if ($PSCmdlet.ShouldProcess('semver and @orrin/dose-units', 'check, save and promote')) {
    foreach ($p in $cfg.Approved) { & (Join-Path $PSScriptRoot 'approve-package.ps1') -Name $p.Name -Version $p.Version -Confirm:$false }
    $reg = Get-FeedRegistry $cfg; $own = Get-Content (Join-Path $root 'packages\dose-units\package.json') -Raw | ConvertFrom-Json
    Push-Location (Join-Path $root 'packages\dose-units')
    try { try { $null = Invoke-Npm @('publish', '--registry', $reg) -Registry $reg } catch { if ("$_" -notmatch '409|already|previously published') { throw }; Write-Note 'already published: a version can never be replaced' } } finally { Pop-Location }
    Add-ToView -Config $cfg -Name $own.name -Version $own.version
    Write-Ok "$($own.name)@$($own.version) is ours, and in the $($cfg.View) view"
}

Write-Step '4a' "The trusted build in $tools, as an immutable release"
$null = Publish-LabRepo -Org $org -Name $cfg.ToolsRepo -SourceDir (Join-Path $root "repos\$($cfg.ToolsRepo)") -Topic $cfg.Topic -Visibility public
if ($PSCmdlet.ShouldProcess($tools, "turn on immutable releases, publish $($cfg.ToolsVersion)")) {
    $null = Invoke-GhApi -Method PUT -Path "repos/$tools/immutable-releases"
    if (-not (Invoke-GhApi -Path "repos/$tools/releases/tags/$($cfg.ToolsVersion)" -AllowNotFound)) {
        Invoke-Native { & gh release create $cfg.ToolsVersion -R $tools --target main --title $cfg.ToolsVersion --notes 'Trusted build and its check' } | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'could not create the release' }
    } else { Write-Note "$($cfg.ToolsVersion) exists and can't change. Changed the workflow? Raise ToolsVersion and the two references to it" }
    Write-Ok "$($cfg.ToolsVersion) is locked"
}

Write-Step '3' 'The build identity: no password, no Azure role, Feed Reader and nothing more'
if (-not (Get-LabRepo -Org $org -Name $cfg.AppRepo -Topic $cfg.Topic)) {
    # GitHub only tells us the subject once the repo exists, so it starts with a README
    $tmp = Join-Path $cfg.StateDir 'seed'; $null = New-Item -ItemType Directory -Force $tmp; Set-Content (Join-Path $tmp 'README.md') "# $($cfg.AppRepo)" -Encoding UTF8
    $null = Publish-LabRepo -Org $org -Name $cfg.AppRepo -SourceDir $tmp -Topic $cfg.Topic -Visibility public
}
if (-not $PSCmdlet.ShouldProcess($cfg.ResourceGroup, 'deploy bicep/main.bicep, then add the identity to Azure DevOps as Feed Reader')) { return }
$subject = "$(Get-GitHubSubjectPrefix -Org $org -Repo $cfg.AppRepo):ref:refs/heads/main"
$o = (Invoke-Az @('deployment', 'sub', 'create', '--name', 't209', '--location', $cfg.Location, '--template-file', (Join-Path $root 'bicep\main.bicep'), '--parameters', "location=$($cfg.Location)", "resourceGroupName=$($cfg.ResourceGroup)", "buildSubject=$subject")).properties.outputs
$ent = "https://vsaex.dev.azure.com/$($cfg.AdoOrg)/_apis/serviceprincipalentitlements"
$sp = $null
for ($i = 1; -not $sp; $i++) {   # Entra needs a moment before Azure DevOps can see a new identity
    $r = Invoke-Ado "${ent}?api-version=7.1-preview.1" -Method post -Body @{ accessLevel = @{ licensingSource = 'account'; accountLicenseType = 'express' }; servicePrincipal = @{ origin = 'aad'; originId = $o.principalId.value; subjectKind = 'servicePrincipal' } }
    if ($r.isSuccess -or $r.servicePrincipalEntitlement) { $sp = $r.servicePrincipalEntitlement } elseif ($i -ge 10) { throw 'Azure DevOps did not accept the identity.' } else { Start-Sleep -Seconds 20 }
}
$idn = (Invoke-Ado "https://vssps.dev.azure.com/$($cfg.AdoOrg)/_apis/identities?subjectDescriptors=$($sp.servicePrincipal.descriptor)&api-version=7.1").value[0]
$null = Invoke-Ado "$feeds/$($cfg.Feed)/permissions?api-version=7.1" -Method patch -Body (, @{ role = 'reader'; identityDescriptor = $idn.descriptor })
@{ entitlementId = $sp.id; identityDescriptor = $idn.descriptor } | ConvertTo-Json | Set-Content (Join-Path $cfg.StateDir 'identity.json') -Encoding UTF8
Write-Ok 'id-t209-build is Feed Reader: it can use the list, not add to it'

Write-Step '4b' "The product repo $app, with a lockfile made from the approved list"
$view = Get-FeedRegistry $cfg $cfg.View
$null = Publish-LabRepo -Org $org -Name $cfg.AppRepo -SourceDir (Join-Path $root "repos\$($cfg.AppRepo)") -Topic $cfg.Topic -Visibility public -BeforeCommit {
    [IO.File]::WriteAllText((Join-Path $PWD '.npmrc'), [IO.File]::ReadAllText((Join-Path $PWD '.npmrc')).Replace('__ADO_ORG__', $cfg.AdoOrg))
    $null = Invoke-Npm @('install', '--package-lock-only', '--ignore-scripts', '--no-audit', '--no-fund') -Registry $view
}
$null = Invoke-GhApi -Method PUT -Path "repos/$app/immutable-releases"
foreach ($s in @('AZURE_CLIENT_ID', $o.clientId.value), @('AZURE_TENANT_ID', $o.tenantId.value)) { $v = $s[1]; $null = Invoke-Native { $v | & gh secret set $s[0] -R $app }; if ($LASTEXITCODE -ne 0) { throw "gh secret set $($s[0]) failed" } }
$null = Invoke-Native { & gh variable set FEED_REGISTRY -R $app --body $view }; if ($LASTEXITCODE -ne 0) { throw 'gh variable set failed' }
Write-Ok "$app is ready. Next: ./run-moves.ps1"
