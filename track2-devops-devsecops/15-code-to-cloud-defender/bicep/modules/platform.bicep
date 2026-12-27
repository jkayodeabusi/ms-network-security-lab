param location string
resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: 'crt215${uniqueString(resourceGroup().id)}'
  location: location
  sku: { name: 'Basic' }
  properties: { adminUserEnabled: false }
}
resource environment 'Microsoft.App/managedEnvironments@2024-03-01' = {
  name: 'cae-t215'
  location: location
  properties: {} // no log workspace: nothing to pay for here
}
resource pull 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-t215-pull'
  location: location
}
resource mayPull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: registry
  name: guid(registry.id, pull.id, 'pull')
  properties: {
    principalId: pull.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d') // AcrPull
  }
}
output registryName string = registry.name
output environmentId string = environment.id
output pullIdentityName string = pull.name
