// T1·15 · Securing an Azure AI app: AI Gateway, Prompt Shields and Defender for AI Services.
// COST: API Management Developer tier bills by the hour from the moment it exists. Model tokens bill per use. Tear down after.
targetScope = 'resourceGroup'

param location string = resourceGroup().location
@description('Short unique suffix for the globally unique names.')
param suffix string = take(uniqueString(resourceGroup().id), 6)
@description('Shown on the API Management instance. Use a role mailbox, not a personal one.')
param publisherEmail string
param modelName string = 'gpt-5.4-mini'
param modelVersion string = '2026-03-17'
@description('Deployment type. Check your quota for this type and model first.')
param modelSku string = 'DataZoneStandard'
@description('Capacity in thousands of tokens per minute.')
param modelCapacity int = 20
param tokensPerMinute int = 4000

// The four switches the lab story flips. Each default is the SAFE value.
@description('Step 3. true = the model accepts account keys (the break-it).')
param allowLocalAuth bool = false
@description('Step 4. false = the model deployment has no Prompt Shields filter (the "before").')
param enableGuardrail bool = true
@description('Steps 2 and 5. false = the gateway passes calls straight through (the "before").')
param enableGatewayControls bool = true
@description('Step 6. false = the billing lookup returns whichever customer the request names (the "before").')
param scopeBillingToCaller bool = true

module ai 'modules/ai.bicep' = {
  name: 'ai'
  params: {
    location: location
    accountName: 'ai-t115-${suffix}'
    modelName: modelName
    modelVersion: modelVersion
    modelCapacity: modelCapacity
    modelSku: modelSku
    allowLocalAuth: allowLocalAuth
    enableGuardrail: enableGuardrail
  }
}

module gateway 'modules/gateway.bicep' = {
  name: 'gateway'
  params: {
    location: location
    apimName: 'apim-t115-${suffix}'
    publisherEmail: publisherEmail
    aiAccountName: ai.outputs.accountName
    tokensPerMinute: tokensPerMinute
    scopeBillingToCaller: scopeBillingToCaller
    enableGatewayControls: enableGatewayControls
  }
}

output aiAccountName string = ai.outputs.accountName
output modelDeployment string = ai.outputs.deploymentName
output apimName string = gateway.outputs.apimName
output gatewayUrl string = gateway.outputs.gatewayUrl
