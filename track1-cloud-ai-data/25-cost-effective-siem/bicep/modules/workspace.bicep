// Step 1 · Workspace, Sentinel, the cap, the two custom tables, roles.
// CommonSecurityLog's tier and retention are NOT declared here: scripts/set-tier.ps1 owns them,
// because a table plan can only change once a week and a redeploy must not undo it.
param name string
param location string
param dailyCapGb int
param operatorObjectId string

resource law 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: name
  location: location
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 90
    workspaceCapping: { dailyQuotaGb: dailyCapGb }
    features: { enableLogAccessUsingOnlyResourcePermissions: true }
  }
}

resource sentinel 'Microsoft.SecurityInsights/onboardingStates@2024-03-01' = {
  name: 'default'
  scope: law
  properties: {}
}

// The small, high-value slice of the firewall logs. Analytics tier, so rules can run on it.
resource alerts 'Microsoft.OperationalInsights/workspaces/tables@2022-10-01' = {
  parent: law
  name: 'FirewallAlerts_CL'
  properties: {
    plan: 'Analytics'
    retentionInDays: 90
    totalRetentionInDays: 365
    schema: {
      name: 'FirewallAlerts_CL'
      columns: [
        { name: 'TimeGenerated', type: 'dateTime' }
        { name: 'DeviceVendor', type: 'string' }
        { name: 'DeviceAction', type: 'string' }
        { name: 'SourceIP', type: 'string' }
        { name: 'DestinationIP', type: 'string' }
        { name: 'DestinationPort', type: 'int' }
        { name: 'LogSeverity', type: 'string' }
        { name: 'Activity', type: 'string' }
      ]
    }
  }
  dependsOn: [ sentinel ]
}

// A source with no built-in connector: the medical-device gateway.
resource devices 'Microsoft.OperationalInsights/workspaces/tables@2022-10-01' = {
  parent: law
  name: 'DeviceGateway_CL'
  properties: {
    plan: 'Analytics'
    retentionInDays: 90
    totalRetentionInDays: 365
    schema: {
      name: 'DeviceGateway_CL'
      columns: [
        { name: 'TimeGenerated', type: 'dateTime' }
        { name: 'DeviceId', type: 'string' }
        { name: 'Ward', type: 'string' }
        { name: 'Event', type: 'string' }
      ]
    }
  }
  dependsOn: [ sentinel ]
}

// Microsoft Sentinel Reader for the operator, on this resource group only.
resource reader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, operatorObjectId, 'sentinel-reader')
  properties: {
    principalId: operatorObjectId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '8d289c81-5878-46d4-8554-54e1e3d8b5cb')
  }
}

output workspaceId string = law.id
