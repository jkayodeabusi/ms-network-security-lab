// T1·11 · Enforcement, fixes, the exception and the lock, on the landing zone resource group only.
param location string = resourceGroup().location
param initiativeId string
param allowedLocations array
param approvedModelAssetIds array
param approvedModelNames array
@description('false is the break-it: the same rules, still in Audit.')
param enforce bool = true
param exemptionExpiresOn string
param legacyStorageName string
param workspaceName string

var builtIn = '/providers/Microsoft.Authorization/policyDefinitions'

resource legacy 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: legacyStorageName }
resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = { name: workspaceName }

// Step 6 · Deny
resource deny 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 't111-enforce'
  properties: {
    displayName: 'T1-11 Guardrails (landing zone)'
    policyDefinitionId: initiativeId
    nonComplianceMessages: [ { message: 'T1-11 guardrail. Ask the platform team for a dated exemption.' } ]
    parameters: {
      effect: { value: enforce ? 'Deny' : 'Audit' }
      locations: { value: allowedLocations }
      models: { value: approvedModelAssetIds }
      names: { value: approvedModelNames }
    }
  }
}

// Step 7 · Modify: resources copy the group's costCenter tag
resource tagFix 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 't111-tag'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    displayName: 'T1-11 Inherit costCenter tag'
    policyDefinitionId: '${builtIn}/ea3f2387-9b95-492a-a190-fcdc54f7b070'
    parameters: { tagName: { value: 'costCenter' } }
  }
}

// Step 8 · DeployIfNotExists: switch SQL auditing on
resource sqlFix 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 't111-sqlaudit'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    displayName: 'T1-11 Turn on SQL auditing'
    policyDefinitionId: '${builtIn}/25da7dfb-0666-4a15-a8f5-402127efd8bb'
    parameters: { logAnalyticsWorkspaceId: { value: logs.id } }
  }
}

// The roles each definition names, for the assignment identities only
resource tagRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, 't111', 'tag')
  properties: {
    principalId: tagFix.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'b24988ac-6180-42a0-ab88-20f7382dd24c')
  }
}
resource logsRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, 't111', 'logs')
  properties: {
    principalId: sqlFix.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '92aaf0da-9dab-42b6-94a3-d43ce8d16293')
  }
}
resource sqlRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, 't111', 'sql')
  properties: {
    principalId: sqlFix.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '056cd41c-7e88-42e1-933e-88ba6a50c9c3')
  }
}

// Step 9 · One exception, with an end date
resource exemption 'Microsoft.Authorization/policyExemptions@2022-07-01-preview' = {
  name: 't111-old-website'
  scope: legacy
  properties: {
    displayName: 'T1-11 Old website files, public until moved'
    description: 'Waiver: the old site still serves files from this account.'
    exemptionCategory: 'Waiver'
    expiresOn: exemptionExpiresOn
    policyAssignmentId: deny.id
    policyDefinitionReferenceIds: [ 'storageNoPublic' ]
  }
}

// Step 10 · Nobody deletes the logs by accident
resource lock 'Microsoft.Authorization/locks@2020-05-01' = {
  name: 't111-keep-logs'
  scope: logs
  properties: { level: 'CanNotDelete', notes: 'T1-11: remove before teardown.' }
}
