// The federated credential: "a token from THIS managed identity counts as this app's proof of identity".
// Issuer, subject and audience must match the token exactly, including upper and lower case.
extension microsoftGraphV1

@description('Object (principal) ID of the managed identity. NOT its client ID: that mistake deploys fine and fails at sign-in.')
param identityPrincipalId string

// 'existing': this module only adds the trust. It never touches the app's permissions.
resource app 'Microsoft.Graph/applications@v1.0' existing = {
  uniqueName: 'app-t103-payroll-sync'
}

resource fic 'Microsoft.Graph/applications/federatedIdentityCredentials@v1.0' = {
  name: '${app.uniqueName}/id-t103-payroll-sync'
  description: 'Trusts the managed identity id-t103-payroll-sync. Replaces the client secret.'
  issuer: '${environment().authentication.loginEndpoint}${tenant().tenantId}/v2.0'
  subject: identityPrincipalId
  audiences: ['api://AzureADTokenExchange']
}
