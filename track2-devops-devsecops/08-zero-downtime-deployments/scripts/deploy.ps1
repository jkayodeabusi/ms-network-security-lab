<#
.SYNOPSIS
    T2·08 Steps 1 and 2 · the repo and its two environments, then the Azure side as a deployment stack, then the settings.
.DESCRIPTION
    -WhatIf changes nothing. It shows Azure's own what-if once the repo exists.
    COST: a P0v3 Linux plan is billed per hour from the moment this finishes until teardown.ps1 runs.
    Needs: gh with scopes repo, workflow. Azure CLI signed in as Owner of a TEST subscription.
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
$null = Assert-AzLab -Config $cfg
$org = $cfg.Org; $root = Split-Path -Parent $PSScriptRoot; $repo = "$org/$($cfg.Repo)"

Write-Step '1' "A PUBLIC repo in $org, and two environments"
$null = Publish-LabRepo -Org $org -Name $cfg.Repo -SourceDir (Join-Path $root "repos\$($cfg.Repo)") -Topic $cfg.Topic -Visibility public
if ($PSCmdlet.ShouldProcess($repo, "environments $($cfg.ReleaseEnvironment) and $($cfg.ContractEnvironment): only main")) {
    $me = Invoke-GhApi -Path 'user'
    foreach ($e in $cfg.ReleaseEnvironment, $cfg.ContractEnvironment) {
        $body = @{ deployment_branch_policy = @{ protected_branches = $false; custom_branch_policies = $true } }
        if ($e -eq $cfg.ContractEnvironment) { $body.reviewers = @(@{ type = 'User'; id = $me.id }) }
        $null = Invoke-GhApi -Method PUT -Path "repos/$repo/environments/$e" -Body $body
        $have = @((Invoke-GhApi -Path "repos/$repo/environments/$e/deployment-branch-policies").branch_policies | Where-Object { $_ } | ForEach-Object name)
        if ($have -notcontains 'main') { $null = Invoke-GhApi -Method POST -Path "repos/$repo/environments/$e/deployment-branch-policies" -Body @{ name = 'main'; type = 'branch' } }
    }
    Write-Ok 'release: the gate decides. Removing a database column: a person decides'
}

Write-Step '2' "Azure, as the deployment stack $($cfg.StackName)"
if (-not (Get-LabRepo -Org $org -Name $cfg.Repo -Topic $cfg.Topic)) { Write-Note 'The repo does not exist yet, so there is no subject to give Azure. Run without -WhatIf first.'; return }
$prefix = Get-GitHubSubjectPrefix -Org $org -Repo $cfg.Repo
$values = @{
    location = $cfg.Location; resourceGroupName = $cfg.ResourceGroup; planSku = $cfg.PlanSku
    releaseSubject = "${prefix}:environment:$($cfg.ReleaseEnvironment)"; contractSubject = "${prefix}:environment:$($cfg.ContractEnvironment)"
    operatorObjectId = (Invoke-Az @('ad', 'signed-in-user', 'show')).id
}
$p = @{}; foreach ($k in $values.Keys) { $p[$k] = @{ value = $values[$k] } }
$paramFile = Join-Path $cfg.StateDir 'main.parameters.json'   # git-ignored: it holds your object ID
[IO.File]::WriteAllText($paramFile, (@{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = $p } | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding $false))
$target = @('--location', $cfg.Location, '--template-file', (Join-Path $root 'bicep\main.bicep'), '--parameters', "@$paramFile")
if (-not $PSCmdlet.ShouldProcess($cfg.StackName, 'deploy bicep/main.bicep as a deployment stack')) {
    Invoke-Native { & az deployment sub what-if --name t208 @target --only-show-errors } | ForEach-Object { ($_ -replace [regex]::Escape($cfg.SubscriptionId), '<subscription>') -replace [regex]::Escape($values.operatorObjectId), '<you>' }
    return
}
foreach ($n in 'Microsoft.Web', 'Microsoft.AppConfiguration', 'Microsoft.ManagedIdentity', 'Microsoft.Insights') {
    if ((Invoke-Az @('provider', 'show', '-n', $n)).registrationState -ne 'Registered') { Write-Note "registering $n (free, takes a minute or two)"; $null = Invoke-Az @('provider', 'register', '-n', $n, '--wait') }
}
# denyDelete: nobody deletes a managed resource by hand, not even an Owner. deleteAll: what leaves the template leaves Azure (facts D1, D2)
for ($i = 1; ; $i++) {   # a tenant's first stack with deny settings registers a service, and that can fail for a few minutes
    try { $s = Invoke-Az (@('stack', 'sub', 'create', '--name', $cfg.StackName, '--deny-settings-mode', 'denyDelete', '--action-on-unmanage', 'deleteAll', '--yes') + $target); break }
    catch { if ($i -ge 8 -or "$_" -notmatch 'DeploymentStackTenantRegistrationFailed') { throw }; Write-Note "Azure is still setting up deny settings for this tenant ($i)"; Start-Sleep -Seconds 60 }
}
$out = $s.outputs; $o = [ordered]@{}
foreach ($k in 'appName', 'productionHost', 'stagingHost', 'flagStoreName', 'deployClientId', 'tenantId') { $o[$k] = $out.$k.value }
$o | ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir 'outputs.json') -Encoding UTF8
Write-Ok "$($cfg.ResourceGroup) deployed"

Write-Step '2b' 'The starting point: the old column, and the flag at 0%'
$flag = (Get-Content (Join-Path $root "repos\$($cfg.Repo)\flags\new-checkout.json") -Raw | ConvertFrom-Json | ConvertTo-Json -Depth 10 -Compress)
$start = @{ 'orders-db:columns' = 'id,total'; '.appconfig.featureflag/new-checkout' = $flag }
foreach ($k in $start.Keys) {
    $f = Join-Path $cfg.StateDir 'kv.json'
    [IO.File]::WriteAllText($f, (@{ value = $start[$k]; content_type = $(if ($k -like '.app*') { 'application/vnd.microsoft.appconfig.ff+json;charset=utf-8' } else { '' }) } | ConvertTo-Json), (New-Object System.Text.UTF8Encoding $false))
    $u = "https://$($o.flagStoreName).azconfig.io/kv/$([uri]::EscapeDataString($k))?api-version=1.0"
    for ($i = 1; ; $i++) {   # a new role takes a few minutes to reach the store
        try { $null = Invoke-Az @('rest', '--method', 'put', '--url', $u, '--resource', 'https://azconfig.io', '--headers', 'Content-Type=application/vnd.microsoft.appconfig.kv+json', '--body', "@$f"); break }
        catch { if ($i -ge 20 -or "$_" -notmatch '403|Forbidden') { throw }; Write-Note "waiting for your role on the flag store ($i)"; Start-Sleep -Seconds 30 }
    }
}
Write-Ok 'orders-db:columns = id,total. new-checkout = staff only'

$secrets = [ordered]@{ AZURE_CLIENT_ID = $o.deployClientId; AZURE_TENANT_ID = $o.tenantId; AZURE_SUBSCRIPTION_ID = $cfg.SubscriptionId }
$vars = [ordered]@{ AZURE_RESOURCE_GROUP = $cfg.ResourceGroup; APP_NAME = $o.appName; FLAG_STORE = $o.flagStoreName; PRODUCTION_HOST = $o.productionHost; STAGING_HOST = $o.stagingHost }
foreach ($k in $secrets.Keys) { $v = $secrets[$k]; $null = Invoke-Native { $v | & gh secret set $k -R $repo }; if ($LASTEXITCODE -ne 0) { throw "gh secret set $k failed" } }
foreach ($k in $vars.Keys) { $null = Invoke-Native { & gh variable set $k -R $repo --body $vars[$k] }; if ($LASTEXITCODE -ne 0) { throw "gh variable set $k failed" } }
Write-Ok "$repo knows where to deploy. Three identifiers, no password."
Write-Host "`nNext: ./run-releases.ps1. The plan is now billed per hour: run ./teardown.ps1 when you're done." -ForegroundColor Yellow
