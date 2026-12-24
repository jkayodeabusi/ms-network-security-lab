// Step 2 · Two identities with no password: one deploys the app, one IS the app.
param location string
param githubSubject string
param tags object

resource deployer 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: 'id-t207-deploy-prod'
  location: location
  tags: tags
}

// The guest list: one repository, one environment. Issuer, subject and audience must match exactly (facts E2).
resource trust 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2024-11-30' = {
  parent: deployer
  name: 'github-claims-assistant-production'
  properties: {
    issuer: 'https://token.actions.githubusercontent.com'
    subject: githubSubject
    audiences: ['api://AzureADTokenExchange']
  }
}

resource appIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: 'id-t207-claims-assistant'
  location: location
  tags: tags
}

output deployIdentityName string = deployer.name
output deployClientId string = deployer.properties.clientId
output deployPrincipalId string = deployer.properties.principalId
output appIdentityId string = appIdentity.id
output appPrincipalId string = appIdentity.properties.principalId
