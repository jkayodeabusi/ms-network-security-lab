// Steps 1 to 3 · Workspace, Sentinel, one custom table for made-up signals, one analytics rule.
param location string
param operatorObjectId string

var workspaceName = 'law-t126-fernleigh'
var columns = [
  { name: 'TimeGenerated', type: 'dateTime' }
  { name: 'Signal', type: 'string' }
  { name: 'AccountName', type: 'string' }
  { name: 'UpnSuffix', type: 'string' }
  { name: 'HostName', type: 'string' }
  { name: 'Detail', type: 'string' }
]

resource law 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaceName
  location: location
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
    workspaceCapping: { dailyQuotaGb: 1 }
  }
}

resource sentinel 'Microsoft.SecurityInsights/onboardingStates@2024-03-01' = {
  name: 'default'
  scope: law
  properties: {}
}

resource table 'Microsoft.OperationalInsights/workspaces/tables@2022-10-01' = {
  parent: law
  name: 'Response_CL'
  properties: {
    plan: 'Analytics'
    schema: { name: 'Response_CL', columns: columns }
  }
  dependsOn: [ sentinel ]
}

resource dcr 'Microsoft.Insights/dataCollectionRules@2023-03-11' = {
  name: 'dcr-t126-signals'
  location: location
  kind: 'Direct'
  properties: {
    streamDeclarations: {
      'Custom-Response_CL': {
        columns: [for c in columns: { name: c.name, type: c.type == 'dateTime' ? 'datetime' : c.type }]
      }
    }
    destinations: { logAnalytics: [ { name: 'siem', workspaceResourceId: law.id } ] }
    dataFlows: [
      { streams: [ 'Custom-Response_CL' ], destinations: [ 'siem' ], transformKql: 'source', outputStream: 'Custom-Response_CL' }
    ]
  }
  dependsOn: [ table ]
}

// Monitoring Metrics Publisher: lets the operator send rows through this rule only.
resource sender 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(dcr.id, operatorObjectId, 'publisher')
  scope: dcr
  properties: {
    principalId: operatorObjectId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '3913510d-42f4-4e42-8a64-420c390055eb')
  }
}

// One alert and one incident per row, so each device is decided on its own.
resource rule 'Microsoft.SecurityInsights/alertRules@2024-03-01' = {
  name: guid(law.id, 't126-intrusion')
  scope: law
  kind: 'Scheduled'
  properties: {
    displayName: 'T1-26 Intrusion signal'
    description: 'Made-up sign-in from abroad or mass file rename.'
    severity: 'High'
    enabled: true
    query: 'Response_CL | where ingestion_time() > ago(5m) and ingestion_time() <= now() | where Signal in ("signin_abroad", "mass_rename") | project TimeGenerated, Signal, AccountName, UpnSuffix, HostName, Detail'
    queryFrequency: 'PT5M'
    queryPeriod: 'PT1H'
    triggerOperator: 'GreaterThan'
    triggerThreshold: 0
    suppressionEnabled: false
    suppressionDuration: 'PT1H'
    tactics: [ 'Impact' ]
    eventGroupingSettings: { aggregationKind: 'AlertPerResult' }
    entityMappings: [
      {
        entityType: 'Account'
        fieldMappings: [
          { identifier: 'Name', columnName: 'AccountName' }
          { identifier: 'UPNSuffix', columnName: 'UpnSuffix' }
        ]
      }
      { entityType: 'Host', fieldMappings: [ { identifier: 'HostName', columnName: 'HostName' } ] }
    ]
    incidentConfiguration: {
      createIncident: true
      groupingConfiguration: { enabled: false, reopenClosedIncident: false, lookbackDuration: 'PT5H', matchingMethod: 'AllEntities' }
    }
  }
  dependsOn: [ table ]
}

output workspaceName string = law.name
output workspaceId string = law.id
output ruleId string = rule.id
output endpoint string = dcr.properties.endpoints.logsIngestion
output immutableId string = dcr.properties.immutableId
