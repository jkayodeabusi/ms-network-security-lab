param location string
param name string
param onTheInternet bool
param holds string
param image string
param buildSubject string
param registryName string
param environmentId string
param pullIdentityName string

resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = { name: registryName }
resource pull 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = { name: pullIdentityName }

resource app 'Microsoft.App/containerApps@2024-10-02-preview' = {
  name: name
  location: location
  tags: { holds: holds }
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${pull.id}': {} } }
  properties: {
    managedEnvironmentId: environmentId
    configuration: {
      ingress: { external: onTheInternet, targetPort: empty(image) ? 80 : 8080, allowInsecure: false }
      registries: [{ server: registry.properties.loginServer, identity: pull.id }]
      identitySettings: [{ identity: pull.id, lifecycle: 'None' }] // the platform pulls with it. The app itself can't use it
    }
    template: {
      containers: [{
        name: name
        image: empty(image) ? 'mcr.microsoft.com/k8se/quickstart:latest' : image
        resources: { cpu: json('0.25'), memory: '0.5Gi' }
      }]
      scale: { minReplicas: 1, maxReplicas: 1 }
    }
  }
}

resource build 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-t215-build-${name}'
  location: location
}
resource main 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: build
  name: 'main'
  properties: { issuer: 'https://token.actions.githubusercontent.com', subject: buildSubject, audiences: ['api://AzureADTokenExchange'] }
}
resource mayPush 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: registry
  name: guid(registry.id, build.id, 'push')
  properties: {
    principalId: build.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '8311e382-0749-4cb8-b61a-304f252e45ec') // AcrPush
  }
}
resource mayUpdate 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: app
  name: guid(app.id, build.id, 'update')
  properties: {
    principalId: build.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '358470bc-b998-42bd-ab17-a7e34c199c0f') // Container Apps Contributor
  }
}
// The app must keep its pull identity when it gets a new image, and that needs the right to hand the identity out
resource mayAssign 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: pull
  name: guid(pull.id, build.id, 'assign')
  properties: {
    principalId: build.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'f1a07417-d97a-45cb-824c-7a7467783830') // Managed Identity Operator
  }
}
resource environment 'Microsoft.App/managedEnvironments@2024-03-01' existing = { name: last(split(environmentId, '/')) }
resource mayJoin 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: environment
  name: guid(environmentId, build.id, 'join')
  properties: {
    principalId: build.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '358470bc-b998-42bd-ab17-a7e34c199c0f')
  }
}
output buildClientId string = build.properties.clientId
