// T2·08 · One resource group: the checkout app with a staging slot, its flag store, the pipeline identity and one alert.
// Deployed as a DEPLOYMENT STACK at subscription scope, so the resource group itself is protected and cleaned up too
// (facts D3, D4). deploy.ps1 asks GitHub for the two subjects. Never type one from memory (T2·07).
targetScope = 'subscription'

param location string
param resourceGroupName string

@description('Has staging slots: Standard (S1) or higher. Basic and Free do not (facts S1).')
param planSku string = 'P0v3'

@description('What GitHub sends for the environment production.')
param releaseSubject string

@description('What GitHub sends for the environment database-contract.')
param contractSubject string

@description('You: may write flags from your own machine.')
param operatorObjectId string

@description('Break-it: an empty string is the App Service default, where ANY answer counts as warmed up (facts S4).')
param warmupStatuses string = '200'

var tags = { lab: 'ms-security-lab-t208', safeToDelete: 'yes' }

resource rg 'Microsoft.Resources/resourceGroups@2024-11-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

module identity 'modules/identity.bicep' = {
  scope: rg
  name: 't208-identity'
  params: { location: location, tags: tags, releaseSubject: releaseSubject, contractSubject: contractSubject }
}

module flags 'modules/flags.bicep' = {
  scope: rg
  name: 't208-flags'
  params: {
    location: location
    tags: tags
    appPrincipalId: identity.outputs.appPrincipalId
    deployPrincipalId: identity.outputs.deployPrincipalId
    operatorObjectId: operatorObjectId
  }
}

module app 'modules/app.bicep' = {
  scope: rg
  name: 't208-app'
  params: {
    location: location
    tags: tags
    planSku: planSku
    warmupStatuses: warmupStatuses
    appIdentityId: identity.outputs.appIdentityId
    appClientId: identity.outputs.appClientId
    deployPrincipalId: identity.outputs.deployPrincipalId
    flagsEndpoint: flags.outputs.endpoint
  }
}

output deployClientId string = identity.outputs.deployClientId
output tenantId string = subscription().tenantId
output appName string = app.outputs.appName
output productionHost string = app.outputs.productionHost
output stagingHost string = app.outputs.stagingHost
output flagStoreName string = flags.outputs.storeName
