<#
.SYNOPSIS
    T1-15: deploys the lab from config. API Management (Developer) takes 30 to 45 minutes the first time and bills by the hour.
.EXAMPLE
    .\deploy.ps1 -WhatIf        # shows the plan, changes nothing
    .\deploy.ps1 -Before        # the naive app: no screening, no budget, unscoped billing lookup
    .\deploy.ps1                # the protected app, from config
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Before)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig

foreach ($p in 'Microsoft.CognitiveServices', 'Microsoft.ApiManagement') {
    if ((az provider show --namespace $p --query registrationState --output tsv) -ne 'Registered' -and $PSCmdlet.ShouldProcess("resource provider $p", 'register')) {
        Invoke-Az @('provider', 'register', '--namespace', $p, '--wait') | Out-Null
    }
}
if ($PSCmdlet.ShouldProcess($cfg.ResourceGroup, 'create resource group')) {
    Invoke-Az @('group', 'create', '--name', $cfg.ResourceGroup, '--location', $cfg.Location, '--tags', 'lab=t1-15') | Out-Null
}

$on = -not $Before
$parameters = @(
    "publisherEmail=$($cfg.PublisherEmail)", "modelName=$($cfg.ModelName)", "modelVersion=$($cfg.ModelVersion)",
    "modelSku=$($cfg.ModelSku)", "modelCapacity=$($cfg.ModelCapacity)", "tokensPerMinute=$($cfg.TokensPerMinute)",
    "allowLocalAuth=$("$([bool]($cfg.AllowLocalAuth -or $Before))".ToLower())",
    "enableGuardrail=$("$([bool]($cfg.EnableGuardrail -and $on))".ToLower())",
    "enableGatewayControls=$("$([bool]($cfg.EnableGatewayControls -and $on))".ToLower())",
    "scopeBillingToCaller=$("$([bool]($cfg.ScopeBillingToCaller -and $on))".ToLower())"
)
$template = Join-Path $script:LabRoot 'bicep\main.bicep'
$verb = if ($PSCmdlet.ShouldProcess($cfg.ResourceGroup, 'deploy main.bicep')) { 'create' } else { 'what-if' }
if ($verb -eq 'what-if' -and (az group exists --name $cfg.ResourceGroup) -ne 'true') {
    Write-Host 'WhatIf: the resource group does not exist yet, so there is nothing to compare against.'; return
}
& az deployment group $verb --resource-group $cfg.ResourceGroup --name $script:Deployment --template-file $template --parameters $parameters --only-show-errors
if ($LASTEXITCODE -ne 0) { throw 'Deployment failed.' }

# Step 7 - Defender for AI Services (subscription wide, off unless config says so)
if ($cfg.EnableDefenderAi -and $PSCmdlet.ShouldProcess('the subscription', 'turn on Defender for AI Services')) {
    $record = Join-Path $script:StateDir 'defender-ai-before.txt'
    if (-not (Test-Path $record)) { (Invoke-Az @('security', 'pricing', 'show', '--name', 'AI')).pricingTier | Set-Content -Path $record }
    Invoke-Az @('security', 'pricing', 'create', '--name', 'AI', '--tier', 'Standard', '--extensions', 'name=AIPromptEvidence', 'isEnabled=True') | Out-Null
}
