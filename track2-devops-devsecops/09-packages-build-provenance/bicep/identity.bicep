param location string
param buildSubject string
resource build 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-t209-build'
  location: location
}
resource main 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: build
  name: 'orrin-pump-console-main'
  properties: {
    issuer: 'https://token.actions.githubusercontent.com'
    subject: buildSubject
    audiences: ['api://AzureADTokenExchange']
  }
}
output clientId string = build.properties.clientId
output principalId string = build.properties.principalId
output tenantId string = build.properties.tenantId
