// The Foundry resource, one model deployment and its guardrail.
param location string
param accountName string
param modelName string
param modelVersion string
param modelCapacity int
param modelSku string
param allowLocalAuth bool
param enableGuardrail bool

resource account 'Microsoft.CognitiveServices/accounts@2025-06-01' = {
  name: accountName
  location: location
  kind: 'AIServices'
  sku: { name: 'S0' }
  identity: { type: 'SystemAssigned' }
  properties: {
    customSubDomainName: accountName // needed for Entra ID sign-in and for the content safety endpoint
    disableLocalAuth: !allowLocalAuth // Step 3 · no account keys
    publicNetworkAccess: 'Enabled'
    allowProjectManagement: true
  }
}

// The Foundry project, so the deployment and its guardrail show up in the Foundry portal.
resource project 'Microsoft.CognitiveServices/accounts/projects@2025-06-01' = {
  parent: account
  name: 'tideline-assistant'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {}
}

// Step 4 · Guardrail on the deployment. "Jailbreak" = user prompt attacks. "Indirect Attack" = attacks inside documents.
resource guardrail 'Microsoft.CognitiveServices/accounts/raiPolicies@2025-06-01' = if (enableGuardrail) {
  parent: account
  name: 't115-guardrail'
  dependsOn: [ project ] // one change to the account at a time
  properties: {
    basePolicyName: 'Microsoft.DefaultV2'
    mode: 'Blocking'
    contentFilters: [
      { name: 'Jailbreak', source: 'Prompt', enabled: true, blocking: true }
      { name: 'Indirect Attack', source: 'Prompt', enabled: true, blocking: true }
    ]
  }
}

resource deployment 'Microsoft.CognitiveServices/accounts/deployments@2025-06-01' = {
  parent: account
  name: 'chat'
  dependsOn: [ project ]
  sku: { name: modelSku, capacity: modelCapacity }
  properties: {
    model: { format: 'OpenAI', name: modelName, version: modelVersion }
    raiPolicyName: enableGuardrail ? guardrail.name : 'Microsoft.DefaultV2'
  }
}

output accountName string = account.name
output deploymentName string = deployment.name
