// The payroll sync app: registration, service principal and ONE application permission (User.Read.All).
// Used by before.bicep (the app as Wrenfield had it) and main.bicep (the same app, fixed). Create-or-update, so both can run.
extension microsoftGraphV1

param prefix string

var graphAppId = '00000003-0000-0000-c000-000000000000' // Microsoft Graph, the same in every tenant

resource graph 'Microsoft.Graph/servicePrincipals@v1.0' existing = {
  appId: graphAppId
}

// Look the permission up by name, so no role GUID is hard-coded.
var userReadAll = filter(graph.appRoles, r => r.value == 'User.Read.All')[0].id

resource app 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: 'app-t103-payroll-sync'
  displayName: '${prefix} Payroll Sync'
  signInAudience: 'AzureADMyOrg'
  requiredResourceAccess: [
    {
      resourceAppId: graphAppId
      resourceAccess: [{ id: userReadAll, type: 'Role' }]
    }
  ]
}

resource sp 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: app.appId
}

// This line IS admin consent for an application permission, as code. Review it like one.
resource consent 'Microsoft.Graph/appRoleAssignedTo@v1.0' = {
  appRoleId: userReadAll
  principalId: sp.id
  resourceId: graph.id
}

output appId string = app.appId
output servicePrincipalId string = sp.id
