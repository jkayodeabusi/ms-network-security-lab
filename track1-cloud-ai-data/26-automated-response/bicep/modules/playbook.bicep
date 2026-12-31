// Steps 5 to 7 · The playbook, its identity and least-privilege roles, and the automation rule.
param location string
param workspaceName string
param ruleId string
param sentinelSpObjectId string
param approver string
param allowedUsers array
param requireApproval bool
param deviceNsgNames array

var clinicalDevices = [ 'vm-t126-mri' ]
var roleIds = {
  sentinelResponder: '3e150937-b8fe-4cfb-8069-0eaf05ecd056'
  sentinelAutomation: 'f4c81013-99ee-4d62-a7ee-b3f1f648599a'
  networkContributor: '4d97b98b-1d4f-4787-a291-c67834d212e7'
}

resource law 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = {
  name: workspaceName
}

resource nsgs 'Microsoft.Network/networkSecurityGroups@2024-05-01' existing = [for n in deviceNsgNames: {
  name: n
}]

resource sentinelConnection 'Microsoft.Web/connections@2016-06-01' = {
  name: 'azuresentinel-t126'
  location: location
  properties: {
    displayName: 'T1-26 Sentinel (managed identity)'
    api: { id: subscriptionResourceId('Microsoft.Web/locations/managedApis', location, 'azuresentinel') }
    #disable-next-line BCP037
    parameterValueType: 'Alternative'
  }
}

// Sends the approval email. A person must authorise this connection once in the portal (guide step 6).
resource mailConnection 'Microsoft.Web/connections@2016-06-01' = {
  name: 'office365-t126'
  location: location
  properties: {
    displayName: 'T1-26 approval mail'
    api: { id: subscriptionResourceId('Microsoft.Web/locations/managedApis', location, 'office365') }
  }
}

resource app 'Microsoft.Logic/workflows@2019-05-01' = {
  name: 'playbook-t126-contain'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    state: 'Enabled'
    definition: loadJsonContent('../../playbook/contain.json')
    parameters: {
      '$connections': {
        value: {
          azuresentinel: {
            id: sentinelConnection.properties.api.id
            connectionId: sentinelConnection.id
            connectionName: sentinelConnection.name
            connectionProperties: { authentication: { type: 'ManagedServiceIdentity' } }
          }
          office365: {
            id: mailConnection.properties.api.id
            connectionId: mailConnection.id
            connectionName: mailConnection.name
          }
        }
      }
      workspaceId: { value: law.id }
      approver: { value: approver }
      allowedUsers: { value: allowedUsers }
      clinicalDevices: { value: clinicalDevices }
      deviceNsgs: { value: toObject(deviceNsgNames, n => replace(n, 'nsg-', ''), n => resourceId('Microsoft.Network/networkSecurityGroups', n)) }
      requireApproval: { value: requireApproval }
    }
  }
}

resource responder 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(law.id, app.id, 'responder')
  scope: law
  properties: {
    principalId: app.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleIds.sentinelResponder)
  }
}

// Network Contributor on the two device rule lists only, not the resource group.
resource contain 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (n, i) in deviceNsgNames: {
  name: guid(nsgs[i].id, app.id, 'contain')
  scope: nsgs[i]
  properties: {
    principalId: app.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleIds.networkContributor)
  }
}]

resource sentinelMayRun 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, sentinelSpObjectId, 'automation')
  properties: {
    principalId: sentinelSpObjectId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleIds.sentinelAutomation)
  }
}

resource automation 'Microsoft.SecurityInsights/automationRules@2024-03-01' = {
  name: guid(law.id, 't126-contain')
  scope: law
  properties: {
    displayName: 'T1-26 Contain on a new intrusion incident'
    order: 1
    triggeringLogic: {
      isEnabled: true
      triggersOn: 'Incidents'
      triggersWhen: 'Created'
      conditions: [ {
        conditionType: 'Property'
        conditionProperties: {
          propertyName: 'IncidentRelatedAnalyticRuleIds'
          operator: 'Contains'
          propertyValues: [ ruleId ]
        }
      } ]
    }
    actions: [ {
      order: 1
      actionType: 'RunPlaybook'
      actionConfiguration: { logicAppResourceId: app.id, tenantId: tenant().tenantId }
    } ]
  }
  dependsOn: [ sentinelMayRun, responder ]
}

output principalId string = app.identity.principalId
