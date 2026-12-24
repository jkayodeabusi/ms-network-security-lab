// Two identities, no passwords (the pattern is T2·07's): one releases the app, one IS the app.
param location string
param tags object
param releaseSubject string
param contractSubject string

resource deployer 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: 'id-t208-release'
  location: location
  tags: tags
}

resource trustRelease 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2024-11-30' = {
  parent: deployer
  name: 'github-checkout-production'
  properties: {
    issuer: 'https://token.actions.githubusercontent.com'
    subject: releaseSubject
    audiences: ['api://AzureADTokenExchange']
  }
}

resource trustContract 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2024-11-30' = {
  parent: deployer
  name: 'github-checkout-database-contract'
  dependsOn: [trustRelease] // credentials on one identity are created one after another (T2·07 facts E4)
  properties: {
    issuer: 'https://token.actions.githubusercontent.com'
    subject: contractSubject
    audiences: ['api://AzureADTokenExchange']
  }
}

// Shared by both slots on purpose: identities are NOT swapped, so a slot without its own copy loses access (facts S6).
resource appIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: 'id-t208-checkout'
  location: location
  tags: tags
}

output deployClientId string = deployer.properties.clientId
output deployPrincipalId string = deployer.properties.principalId
output appIdentityId string = appIdentity.id
output appClientId string = appIdentity.properties.clientId
output appPrincipalId string = appIdentity.properties.principalId
