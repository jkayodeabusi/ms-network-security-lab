<#
.SYNOPSIS
    T2·07 Steps 1 to 5 · two public repos with a gated environment, then the Azure side with Bicep, then the three IDs.
.DESCRIPTION
    Order matters: the repo has to exist first, because GitHub decides its OIDC subject and Bicep needs that text.
    -WhatIf changes nothing. It shows Azure's own what-if once the repos exist.
    Needs: gh with scopes repo, workflow. Azure CLI signed in as Owner (it creates role assignments) of a TEST subscription.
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
$org = $cfg.Org; $root = Split-Path -Parent $PSScriptRoot; $repo = "$org/$($cfg.AppRepo)"

Write-Step '1' "Two PUBLIC repos in $org (on a Free org, reviewers and timers only work on public repos)"
foreach ($n in $cfg.AppRepo, $cfg.PlaygroundRepo) {
    $null = Publish-LabRepo -Org $org -Name $n -SourceDir (Join-Path $root "repos\$n") -Topic $cfg.Topic -Visibility public
}
if ($PSCmdlet.ShouldProcess("$repo environment $($cfg.Environment)", 'only main, a reviewer, a wait timer')) {
    $me = Invoke-GhApi -Path 'user'
    $null = Invoke-GhApi -Method PUT -Path "repos/$repo/environments/$($cfg.Environment)" -Body @{
        wait_timer = $cfg.WaitMinutes; prevent_self_review = $cfg.PreventSelfReview
        reviewers = @(@{ type = 'User'; id = $me.id })
        deployment_branch_policy = @{ protected_branches = $false; custom_branch_policies = $true }
    }
    $have = @((Invoke-GhApi -Path "repos/$repo/environments/$($cfg.Environment)/deployment-branch-policies").branch_policies | Where-Object { $_ } | ForEach-Object name)
    if ($have -notcontains 'main') { $null = Invoke-GhApi -Method POST -Path "repos/$repo/environments/$($cfg.Environment)/deployment-branch-policies" -Body @{ name = 'main'; type = 'branch' } }
    if (-not (Invoke-GhApi -Path "repos/$repo/git/ref/heads/$($cfg.AttackBranch)" -AllowNotFound)) {
        $sha = (Invoke-GhApi -Path "repos/$repo/git/ref/heads/main").object.sha
        $null = Invoke-GhApi -Method POST -Path "repos/$repo/git/refs" -Body @{ ref = "refs/heads/$($cfg.AttackBranch)"; sha = $sha }
    }
    Write-Ok "environment '$($cfg.Environment)' is gated; branch '$($cfg.AttackBranch)' is ready for move 3"
    Write-Note 'Admins can still bypass the rules: untick it by hand (guide G1)'
}

Write-Step '2-4' 'Azure: identity and trust, two vaults, the app'
if (-not (Get-LabRepo -Org $org -Name $cfg.AppRepo -Topic $cfg.Topic)) { Write-Note 'The repo does not exist yet, so there is no subject to give Azure. Run without -WhatIf first.'; return }
$subject = "$(Get-GitHubSubjectPrefix -Org $org -Repo $cfg.AppRepo):environment:$($cfg.Environment)"
Write-Ok "GitHub will send: $subject"

$canaryFile = Join-Path $cfg.StateDir 'canary.txt'   # a harmless marker, kept so run-moves.ps1 can recognise it in the log
if (-not (Test-Path $canaryFile)) { [IO.File]::WriteAllText($canaryFile, 'CANARY-NOT-A-SECRET-' + [guid]::NewGuid().ToString('N').Substring(0, 12)) }
$paramFile = Join-Path $cfg.StateDir 'main.parameters.json'
New-ParameterFile -Path $paramFile -Values @{
    location = $cfg.Location; resourceGroupName = $cfg.ResourceGroup; githubSubject = $subject
    aiEndpoint = $cfg.AiEndpoint; canary = [IO.File]::ReadAllText($canaryFile)
}
$target = @('--location', $cfg.Location, '--template-file', (Join-Path $root 'bicep\main.bicep'), '--parameters', "@$paramFile")
if (-not $PSCmdlet.ShouldProcess("resource group $($cfg.ResourceGroup)", 'deploy bicep/main.bicep')) {
    Invoke-Native { & az deployment sub what-if --name t207 @target --only-show-errors } | ForEach-Object { ($_ -replace [regex]::Escape($cfg.SubscriptionId), '<subscription>') }
    return
}
foreach ($p in 'Microsoft.App', 'Microsoft.KeyVault', 'Microsoft.ManagedIdentity') {
    if ((Invoke-Az @('provider', 'show', '-n', $p)).registrationState -ne 'Registered') {
        Write-Note "registering $p on the subscription (free, takes a minute or two)"
        $null = Invoke-Az @('provider', 'register', '-n', $p, '--wait')
    }
}
$d = Invoke-Az (@('deployment', 'sub', 'create', '--name', 't207') + $target)
$o = $d.properties.outputs
Write-Ok "$($cfg.ResourceGroup) deployed"

Write-Step '5' 'Three identifiers in both repos (the attacker gets them too)'
$values = [ordered]@{ AZURE_CLIENT_ID = $o.deployClientId.value; AZURE_TENANT_ID = $o.tenantId.value; AZURE_SUBSCRIPTION_ID = $cfg.SubscriptionId }
$vars = [ordered]@{ AZURE_RESOURCE_GROUP = $cfg.ResourceGroup; APP_NAME = $o.appName.value; PIPELINE_VAULT = $o.pipelineVaultName.value }
foreach ($r in $repo, "$org/$($cfg.PlaygroundRepo)") {
    foreach ($k in $values.Keys) {
        $v = $values[$k]; $null = Invoke-Native { $v | & gh secret set $k -R $r }
        if ($LASTEXITCODE -ne 0) { throw "gh secret set $k on $r failed" }
    }
    foreach ($k in $vars.Keys) {
        $null = Invoke-Native { & gh variable set $k -R $r --body $vars[$k] }
        if ($LASTEXITCODE -ne 0) { throw "gh variable set $k on $r failed" }
    }
    Write-Ok "$r has the IDs. None of them is a password."
}
Write-Host "`nNext: guide G1 (admin bypass), then ./run-moves.ps1. A new federated credential can take a few minutes to work (facts E4)."
