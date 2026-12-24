// T2·07 · One resource group: the deploy identity, two vaults, and the claims assistant (a public sample image).
// deploy.ps1 asks GitHub for the subject and passes it in. Never type a subject from memory (facts O4, E3).
targetScope = 'subscription'

param location string
param resourceGroupName string

@description('The exact OIDC subject GitHub sends for the trusted repo and environment.')
param githubSubject string

@description('The AI app endpoint. A harmless placeholder in the lab. The real app is T1·15.')
@secure()
param aiEndpoint string

@description('A harmless marker the leak demo prints on purpose. Never a real secret.')
@secure()
param canary string

param containerImage string = 'mcr.microsoft.com/k8se/quickstart:latest'

var tags = { lab: 'ms-security-lab-t207', safeToDelete: 'yes' }

resource rg 'Microsoft.Resources/resourceGroups@2024-11-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

module identity 'modules/identity.bicep' = {
  scope: rg
  name: 't207-identity'
  params: { location: location, githubSubject: githubSubject, tags: tags }
}

module vaults 'modules/vaults.bicep' = {
  scope: rg
  name: 't207-vaults'
  params: {
    location: location
    tags: tags
    aiEndpoint: aiEndpoint
    canary: canary
    appPrincipalId: identity.outputs.appPrincipalId
    deployPrincipalId: identity.outputs.deployPrincipalId
  }
}

module app 'modules/app.bicep' = {
  scope: rg
  name: 't207-app'
  params: {
    location: location
    tags: tags
    containerImage: containerImage
    appIdentityId: identity.outputs.appIdentityId
    deployPrincipalId: identity.outputs.deployPrincipalId
    aiEndpointUri: vaults.outputs.aiEndpointUri
  }
}

output tenantId string = subscription().tenantId
output deployClientId string = identity.outputs.deployClientId
output deployIdentityName string = identity.outputs.deployIdentityName
output pipelineVaultName string = vaults.outputs.pipelineVaultName
output appName string = app.outputs.appName
output appFqdn string = app.outputs.appFqdn
