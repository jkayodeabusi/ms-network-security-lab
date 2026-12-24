// Step 3 · One vault per reader, with the role on the vault (facts K1). The deploy identity has no role on the app's vault.
param location string
param tags object
param appPrincipalId string
param deployPrincipalId string
@secure()
param aiEndpoint string
@secure()
param canary string

var secretsUser = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
var suffix = uniqueString(subscription().id, resourceGroup().id)
// Lab only: 7-day soft delete and no purge protection, so teardown.ps1 can really remove them. In production, turn purge
// protection on (Key Vault itself: FF03).
var vaultProperties = {
  tenantId: subscription().tenantId
  sku: { family: 'A', name: 'standard' }
  enableRbacAuthorization: true
  enableSoftDelete: true
  softDeleteRetentionInDays: 7
}

resource appVault 'Microsoft.KeyVault/vaults@2024-11-01' = {
  name: take('kv-t207-app-${suffix}', 24)
  location: location
  tags: tags
  properties: vaultProperties
}

resource pipelineVault 'Microsoft.KeyVault/vaults@2024-11-01' = {
  name: take('kv-t207-pipe-${suffix}', 24)
  location: location
  tags: tags
  properties: vaultProperties
}

resource endpoint 'Microsoft.KeyVault/vaults/secrets@2024-11-01' = {
  parent: appVault
  name: 'ai-endpoint'
  properties: { value: aiEndpoint }
}

resource marker 'Microsoft.KeyVault/vaults/secrets@2024-11-01' = {
  parent: pipelineVault
  name: 'demo-canary'
  properties: { value: canary }
}

resource appReads 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: appVault
  name: guid(appVault.id, appPrincipalId, secretsUser)
  properties: { roleDefinitionId: secretsUser, principalId: appPrincipalId, principalType: 'ServicePrincipal' }
}

resource pipelineReads 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: pipelineVault
  name: guid(pipelineVault.id, deployPrincipalId, secretsUser)
  properties: { roleDefinitionId: secretsUser, principalId: deployPrincipalId, principalType: 'ServicePrincipal' }
}

// The dependency makes the app wait for its role
output aiEndpointUri string = '${appVault.properties.vaultUri}secrets/${endpoint.name}'
output appRoleId string = appReads.id
output pipelineVaultName string = pipelineVault.name
