<#
.SYNOPSIS
    T1·14 · builds the same end state as guide/click-through.md.
.DESCRIPTION
    Needs: Azure CLI with Bicep. Owner of a TEST subscription, and permission to create an Entra group and app
    registration. Supports -WhatIf. Run attack.ps1 and verify.ps1 afterwards; teardown.ps1 the same day.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $SkipImages)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg

Write-Host "`n# Step 0 · Resource providers, group, admin group"
if ($PSCmdlet.ShouldProcess('subscription', 'register providers')) {
    foreach ($p in 'Compute', 'Network', 'ContainerService', 'ContainerRegistry', 'ManagedIdentity', 'Storage', 'Web', 'App', 'Logic', 'OperationalInsights', 'PolicyInsights', 'Security') {
        Invoke-Az provider register --namespace "Microsoft.$p" --wait | Out-Null
    }
}

if ($cfg.EnableDefenderForContainers) {
    Write-Host "`n# Step 2 · Defender for Containers ON (paid, per node vCore)"
    if ($PSCmdlet.ShouldProcess('subscription', 'Defender for Containers = Standard')) {
        $was = Invoke-Az security pricing show -n Containers --query pricingTier -o tsv
        $f = Join-Path $script:StateDir 'defender-before.txt'
        if (-not (Test-Path $f)) { Set-Content $f $was }
        Invoke-Az security pricing create -n Containers --tier standard `
            --extensions name=ContainerRegistriesVulnerabilityAssessments isEnabled=True `
            --extensions name=AgentlessDiscoveryForKubernetes isEnabled=True `
            --extensions name=ContainerSensor isEnabled=True | Out-Null
    }
} else { Write-Host "`n# Step 2 · Defender for Containers left as it is (EnableDefenderForContainers is off)" }

if (-not $PSCmdlet.ShouldProcess($cfg.ResourceGroup, 'deploy the lab')) { return }
Invoke-Az group create -n $cfg.ResourceGroup -l $cfg.Location --tags lab=t1-14 | Out-Null

$groupId = Invoke-Az ad group list --filter "displayName eq '$($cfg.AdminGroupName)'" --query '[0].id' -o tsv
if (-not $groupId) { $groupId = Invoke-Az ad group create --display-name $cfg.AdminGroupName --mail-nickname t114aksadmins --query id -o tsv }
$me = Invoke-Az ad signed-in-user show --query id -o tsv
if ((Invoke-Az ad group member check -g $groupId --member-id $me --query value -o tsv) -ne 'true') {
    Invoke-Az ad group member add -g $groupId --member-id $me | Out-Null
}

if ($cfg.EnableDefenderForContainers) {
    Invoke-Az monitor log-analytics workspace create -g $cfg.ResourceGroup -n log-t114-defender -l $cfg.Location | Out-Null
}

$clientId = ''
if ($cfg.EnableServerless) {
    $clientId = Invoke-Az ad app list --filter "displayName eq '$($cfg.AppName)'" --query '[0].appId' -o tsv
    if (-not $clientId) {
        $clientId = Invoke-Az ad app create --display-name $cfg.AppName --sign-in-audience AzureADMyOrg --query appId -o tsv
        Invoke-Az ad app update --id $clientId --identifier-uris "api://$clientId" | Out-Null
    }
}

Write-Host "`n# Steps 1 to 6 · Bicep (policy effect: $($cfg.PolicyEffect)). AKS takes about 10 minutes."
$values = @{ aksAdminGroupId = $groupId; policyEffect = $cfg.PolicyEffect; enableServerless = [bool]$cfg.EnableServerless
    allowedCallerCidr = $cfg.AllowedCallerCidr; webhookClientId = "$clientId"; nodeVmSize = $cfg.NodeVmSize
    enableDefenderSensor = [bool]$cfg.EnableDefenderForContainers }
$p = @{}; foreach ($k in $values.Keys) { $p[$k] = @{ value = $values[$k] } }
$params = Join-Path $script:StateDir 'main.parameters.json'
@{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = $p } |
    ConvertTo-Json -Depth 8 | Set-Content $params -Encoding ascii

# The images must be in the registry before the front end can start, so build the base first, without it.
$template = Join-Path $script:LabRoot 'bicep/main.bicep'
if (-not $SkipImages) {
    Invoke-Az deployment group create -g $cfg.ResourceGroup -n t114-base --template-file $template --parameters "@$params" --parameters enableServerless=false | Out-Null
    $reg = Invoke-Az acr list -g $cfg.ResourceGroup --query '[0].name' -o tsv
    $images = [ordered]@{
        'base/python:3.12'           = 'mcr.microsoft.com/azurelinux/base/python:3.12'
        'tools/azure-cli:latest'     = 'mcr.microsoft.com/azure-cli:latest'
        # Deliberately old: known CVEs for the scanner to find. It runs nothing harmful.
        'inference/model-server:old' = 'docker.io/library/python:3.8.0-slim'
    }
    foreach ($target in $images.Keys) {
        Invoke-Az acr import -n $reg --source $images[$target] --image $target --force | Out-Null
        Write-Host "  imported $target"
    }
}

$outputs = Invoke-Az deployment group create -g $cfg.ResourceGroup -n t114-main --template-file $template --parameters "@$params" --query properties.outputs -o json | Out-String | ConvertFrom-Json
$flat = [ordered]@{}; foreach ($o in $outputs.PSObject.Properties) { $flat[$o.Name] = $o.Value.value }
$flat | ConvertTo-Json | Set-Content (Join-Path $script:StateDir 'outputs.json') -Encoding ascii

Write-Host "`n# Step 3 · The model weights (a placeholder file) and the Kubernetes objects"
$sa = $flat.modelStorageName
$saId = Invoke-Az storage account show -n $sa -g $cfg.ResourceGroup --query id -o tsv
if (-not (Invoke-Az role assignment list --assignee $me --scope $saId --query "[?roleDefinitionName=='Storage Blob Data Contributor'].id" -o tsv)) {
    Invoke-Az role assignment create --assignee-object-id $me --assignee-principal-type User --role 'Storage Blob Data Contributor' --scope $saId | Out-Null
}
$weights = Join-Path $script:StateDir 'model-weights.txt'
Set-Content $weights 'placeholder weights for Quillfern fine-tuned model' -Encoding ascii
for ($i = 1; ; $i++) {
    az storage blob upload --account-name $sa -c weights -n model-weights.txt -f $weights --auth-mode login --overwrite --only-show-errors | Out-Null
    if ($LASTEXITCODE -eq 0) { break }
    if ($i -ge 10) { throw 'Upload failed: the role assignment has not arrived.' }
    Start-Sleep -Seconds 30
}
$manifest = Expand-Manifest 'model-server.yaml' @{ REGISTRY = $flat.loginServer; CLIENT_ID = $flat.modelClientId; STORAGE = $sa }
$r = Invoke-Kube $cfg 'kubectl apply -f model-server.yaml' $manifest
Write-Host $r.Log
if ($r.Code -ne 0) { throw 'kubectl apply failed.' }

Write-Host "`nDone. Policy can take 15 to 30 minutes to reach the cluster. Then: .\attack.ps1 and .\verify.ps1"
