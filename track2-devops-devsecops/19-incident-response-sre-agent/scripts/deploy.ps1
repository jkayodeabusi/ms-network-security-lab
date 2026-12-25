<#
.SYNOPSIS
    T2·19 Steps 1 and 2 · the repo, three services on Azure, the traces, the alert, the workbook, and release 1.
.DESCRIPTION
    COST: one P0v3 Linux plan, billed per hour until teardown.ps1. The Azure SRE Agent (paid) stays off unless config says so.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab -New -Latch:$IUnderstandThisIsNotATestOrg; $repo = $cfg.Full

Write-Step '1' 'A public repo, two environments, two labels'
if (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic) { Write-Note "$($cfg.Repo) exists already, so its code is left alone" }
else { $null = Publish-LabRepo -Org $cfg.Org -Name $cfg.Repo -SourceDir (Join-Path $LabRoot "repos\$($cfg.Repo)") -Topic $cfg.Topic -Visibility public -Message 'Release 1' }
if (-not $PSCmdlet.ShouldProcess($repo, 'environments, labels, then Azure: one plan (billed per hour), three apps, Application Insights, one alert')) { return }
foreach ($e in 'production', 'responder') {
    $null = Invoke-GhApi -Method PUT -Path "repos/$repo/environments/$e" -Body @{ deployment_branch_policy = @{ protected_branches = $false; custom_branch_policies = $true } }
    if (@((Invoke-GhApi -Path "repos/$repo/environments/$e/deployment-branch-policies").branch_policies.name) -notcontains 'main') { $null = Invoke-GhApi -Method POST -Path "repos/$repo/environments/$e/deployment-branch-policies" -Body @{ name = 'main'; type = 'branch' } }
}
foreach ($l in 'incident', 'pipeline') { if (-not (Invoke-GhApi -Path "repos/$repo/labels/$l" -AllowNotFound)) { $null = Invoke-GhApi -Method POST -Path "repos/$repo/labels" -Body @{ name = $l; color = 'C8553D' } } }
Write-Ok 'only main may deploy, and only main may start the responder'

Write-Step '1' 'Azure: shop, seats, mailer'
foreach ($n in 'Microsoft.Web', 'Microsoft.ManagedIdentity', 'Microsoft.Insights', 'Microsoft.OperationalInsights', 'Microsoft.AlertsManagement') { if ((Invoke-Az @('provider', 'show', '-n', $n)).registrationState -ne 'Registered') { Write-Note "registering $n"; $null = Invoke-Az @('provider', 'register', '-n', $n, '--wait') } }
$prefix = Get-GitHubSubjectPrefix -Org $cfg.Org -Repo $cfg.Repo
$d = Invoke-Az @('deployment', 'sub', 'create', '--name', 't219', '--location', $cfg.Location, '--template-file', (Join-Path $LabRoot 'bicep\main.bicep'), '--parameters',
    "location=$($cfg.Location)", "dataLocation=$($cfg.DataLocation)", "resourceGroupName=$($cfg.ResourceGroup)", "deploySubject=${prefix}:environment:production", "responderSubject=${prefix}:environment:responder", "enableSreAgent=$("$($cfg.EnableSreAgent)".ToLower())")
$o = $d.properties.outputs; $out = [ordered]@{}; foreach ($k in 'insightsAppId', 'insightsName', 'appNames', 'deployClientId', 'responderClientId', 'tenantId') { $out[$k] = $o.$k.value }
Save-State $cfg 'outputs.json' $out; $cfg['Out'] = Get-LabOutput -Config $cfg; $cfg['Shop'] = "https://$($cfg.Out.appNames.shop).azurewebsites.net"
Write-Ok "$($cfg.ResourceGroup): three services, Application Insights, the alert, the workbook"
$secrets = [ordered]@{ AZURE_CLIENT_ID = $out.deployClientId; RESPONDER_CLIENT_ID = $out.responderClientId; AZURE_TENANT_ID = $out.tenantId; AZURE_SUBSCRIPTION_ID = $cfg.SubscriptionId }
foreach ($k in $secrets.Keys) { $v = $secrets[$k]; $null = Invoke-Native { $v | & gh secret set $k -R $repo }; if ($LASTEXITCODE) { throw "gh secret set $k failed" } }
$vars = [ordered]@{ AZURE_RESOURCE_GROUP = $cfg.ResourceGroup; INSIGHTS_APP_ID = $out.insightsAppId; APP_NAMES = ($out.appNames | ConvertTo-Json -Compress) }
foreach ($k in $vars.Keys) { $f = Join-Path $cfg.StateDir 'var.json'; [IO.File]::WriteAllText($f, (@{ name = $k; value = $vars[$k] } | ConvertTo-Json)); $m = if (Invoke-GhApi -Path "repos/$repo/actions/variables/$k" -AllowNotFound) { @('PATCH', "repos/$repo/actions/variables/$k") } else { @('POST', "repos/$repo/actions/variables") }; $null = Invoke-GhApi -Method $m[0] -Path $m[1] -Body @{ name = $k; value = $vars[$k] } }

Write-Step '2' 'Release 1, to all three'
Start-Sleep -Seconds 20
$run = Start-Flow $cfg 'deploy.yml' @{ apps = 'shop seats mailer' }
Get-Marks $cfg $run 'DEPLOYED' | ForEach-Object { Write-Ok $_ }
if ($run.conclusion -ne 'success') { throw "the deploy run ended with '$($run.conclusion)'" }
foreach ($s in 'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'B1', 'B2', 'B3', 'B4', 'B5', 'B6') { $null = Invoke-RestMethod -Method Post "$($cfg.Shop)/hold?seat=$s" -TimeoutSec 60 }
Write-Ok "$(Get-Held $cfg) seats are held in people's carts"
Write-Host "`
Next, in a second window:  node tools/load.mjs $($cfg.Shop) 60" -ForegroundColor Yellow
Write-Host 'The plan is billed per hour from now on. ./teardown.ps1 ends that.' -ForegroundColor Yellow
