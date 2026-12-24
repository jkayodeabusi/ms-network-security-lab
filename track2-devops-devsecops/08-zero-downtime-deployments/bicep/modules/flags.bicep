// Step 5 · The switchboard: feature flags live outside the app, so turning one off needs no deploy.
param location string
param tags object
param appPrincipalId string
param deployPrincipalId string
param operatorObjectId string

var readerRole = '516239f1-63e1-4d78-a4de-a74fb236a071' // App Configuration Data Reader
var ownerRole = '5ae67dd6-50cb-40e7-96ff-dc2bfa4b606b' // App Configuration Data Owner

resource store 'Microsoft.AppConfiguration/configurationStores@2024-05-01' = {
  name: 'appcs-t208-${uniqueString(resourceGroup().id)}'
  location: location
  tags: tags
  sku: { name: 'free' } // 1,000 requests a day, no SLA: lab only (facts F4)
  properties: { disableLocalAuth: true } // no access keys: Entra only
}

resource appReads 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: store
  name: guid(store.id, appPrincipalId, readerRole)
  properties: {
    principalId: appPrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', readerRole)
  }
}

resource pipelineWrites 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: store
  name: guid(store.id, deployPrincipalId, ownerRole)
  properties: {
    principalId: deployPrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', ownerRole)
  }
}

resource operatorWrites 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: store
  name: guid(store.id, operatorObjectId, ownerRole)
  properties: {
    principalId: operatorObjectId
    principalType: 'User'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', ownerRole)
  }
}

output endpoint string = store.properties.endpoint
output storeName string = store.name
