// T1·03 · The "before" state: Wrenfield Payroll on the day of the incident. Deployed by scripts/plant-before.ps1.
//   - A SIMULATED "AI Mail Assistant": an app registration and nothing else. No code, no server, no credential. It can't read mail.
//   - One delegated grant per test user: exactly the object Entra stores when someone clicks Accept on a consent screen.
//   - The payroll sync app, as it was before the fix. plant-before.ps1 adds its client secret (Graph Bicep can't).
extension microsoftGraphV1

param prefix string = 'T1-03'

@description('UPNs of the test users who "clicked Accept".')
@minLength(1)
param victimUpns array

resource graph 'Microsoft.Graph/servicePrincipals@v1.0' existing = {
  appId: '00000003-0000-0000-c000-000000000000'
}

resource victims 'Microsoft.Graph/users@v1.0' existing = [for upn in victimUpns: {
  userPrincipalName: upn
}]

resource aiApp 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: 'app-t103-ai-mail-assistant'
  displayName: '${prefix} AI Mail Assistant (simulated)'
  signInAudience: 'AzureADMyOrg'
  web: { redirectUris: ['http://localhost'] } // only for the optional consent-screen step in the guide
}

resource aiSp 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: aiApp.appId
}

resource grants 'Microsoft.Graph/oauth2PermissionGrants@v1.0' = [for (upn, i) in victimUpns: {
  clientId: aiSp.id
  consentType: 'Principal' // one user said yes for themselves
  principalId: victims[i].id
  resourceId: graph.id
  scope: 'openid profile offline_access User.Read Mail.Read'
}]

module payrollApp 'modules/payroll-app.bicep' = {
  name: 't103-payroll-app-before'
  params: { prefix: prefix }
}

output aiAppId string = aiApp.appId
output payrollAppId string = payrollApp.outputs.appId
