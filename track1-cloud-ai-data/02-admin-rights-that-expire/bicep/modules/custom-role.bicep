// T1·02 · Step 4 · "App Operator": what the contractor actually does, and nothing else.
// Restart the app, swap deployment slots, read. No write, no delete, no role assignments, no locks.
// Scoped to this resource group only. (Azure allows up to 5,000 custom roles per tenant: facts.md P16.)

param prefix string

@description('Object ID of the user who gets this role (the contractor).')
param principalId string

var roleName = guid(resourceGroup().id, 'T1-02 App Operator')

resource appOperator 'Microsoft.Authorization/roleDefinitions@2022-04-01' = {
  name: roleName
  properties: {
    roleName: '${prefix} App Operator (${resourceGroup().name})'
    description: 'Restart apps and swap slots in this resource group. No delete, no write, no access management.'
    type: 'CustomRole'
    permissions: [
      {
        actions: [
          'Microsoft.Resources/subscriptions/resourceGroups/read'
          'Microsoft.Web/serverfarms/read'
          'Microsoft.Web/sites/read'
          'Microsoft.Web/sites/restart/action'
          'Microsoft.Web/sites/slots/read'
          'Microsoft.Web/sites/slotsswap/action'
          'Microsoft.Web/sites/slots/slotsswap/action'
        ]
        notActions: []
      }
    ]
    assignableScopes: [ resourceGroup().id ]
  }
}

resource assignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, principalId, appOperator.id)
  properties: {
    roleDefinitionId: appOperator.id
    principalId: principalId
    principalType: 'User'
    description: 'T1-02: the contractor gets App Operator, not Owner.'
  }
}

output roleDefinitionId string = appOperator.id
