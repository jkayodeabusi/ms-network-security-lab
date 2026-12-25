// The loan intake agent as its builder left it: an app registration, no sponsor, and one permission that opens every site.
extension microsoftGraphV1

param prefix string
param graphAppId string
param identityPrincipalId string

resource graph 'Microsoft.Graph/servicePrincipals@v1.0' existing = {
  appId: graphAppId
}

// Look the permission up by name, so no role GUID is hard-coded.
var sitesReadWriteAll = filter(graph.appRoles, r => r.value == 'Sites.ReadWrite.All')[0].id

resource app 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: 'app-t104-loan-intake-old'
  displayName: '${prefix} Loan intake agent (old app)'
  signInAudience: 'AzureADMyOrg'
}

resource fic 'Microsoft.Graph/applications/federatedIdentityCredentials@v1.0' = {
  name: '${app.uniqueName}/id-t104-agents'
  issuer: '${environment().authentication.loginEndpoint}${tenant().tenantId}/v2.0'
  subject: identityPrincipalId
  audiences: ['api://AzureADTokenExchange']
}

resource sp 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: app.appId
}

// The oversized key: read AND write, on every SharePoint site in the tenant.
resource key 'Microsoft.Graph/appRoleAssignedTo@v1.0' = {
  appRoleId: sitesReadWriteAll
  principalId: sp.id
  resourceId: graph.id
}
