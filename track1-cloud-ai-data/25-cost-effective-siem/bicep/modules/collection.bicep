// Steps 3 to 6 · Data collection rules.
param location string
param workspaceId string
param operatorObjectId string
param enableWindows bool

var dest = [ { name: 'siem', workspaceResourceId: workspaceId } ]

// Step 3 · Syslog and CEF from the forwarder. Different facilities, so nothing lands twice.
// The CEF stream goes two ways: everything to CommonSecurityLog (cheap once it is in the lake),
// and only severity 7 and above to an analytics table that rules can watch.
resource linux 'Microsoft.Insights/dataCollectionRules@2023-03-11' = {
  name: 'dcr-t125-linux'
  location: location
  kind: 'Linux'
  properties: {
    dataSources: {
      syslog: [
        {
          name: 'cef'
          streams: [ 'Microsoft-CommonSecurityLog' ]
          facilityNames: [ 'local4' ]
          logLevels: [ 'Info', 'Notice', 'Warning', 'Error', 'Critical', 'Alert', 'Emergency' ]
        }
        {
          name: 'syslog'
          streams: [ 'Microsoft-Syslog' ]
          facilityNames: [ 'auth', 'authpriv', 'daemon' ]
          logLevels: [ 'Warning', 'Error', 'Critical', 'Alert', 'Emergency' ]
        }
      ]
    }
    destinations: { logAnalytics: dest }
    dataFlows: [
      { streams: [ 'Microsoft-CommonSecurityLog' ], destinations: [ 'siem' ] }
      {
        streams: [ 'Microsoft-CommonSecurityLog' ]
        destinations: [ 'siem' ]
        transformKql: 'source | where toint(LogSeverity) >= 7 | project TimeGenerated, DeviceVendor, DeviceAction, SourceIP, DestinationIP, DestinationPort, LogSeverity, Activity'
        outputStream: 'Custom-FirewallAlerts_CL'
      }
      { streams: [ 'Microsoft-Syslog' ], destinations: [ 'siem' ] }
    ]
  }
}

// Step 4 · Windows security events, only the IDs a SOC acts on. (WEF: collect on one server the same way.)
resource windows 'Microsoft.Insights/dataCollectionRules@2023-03-11' = if (enableWindows) {
  name: 'dcr-t125-windows'
  location: location
  kind: 'Windows'
  properties: {
    dataSources: {
      windowsEventLogs: [
        {
          name: 'security'
          streams: [ 'Microsoft-SecurityEvent' ]
          xPathQueries: [ 'Security!*[System[(EventID=4624 or EventID=4625 or EventID=4672 or EventID=4720)]]' ]
        }
      ]
    }
    destinations: { logAnalytics: dest }
    dataFlows: [ { streams: [ 'Microsoft-SecurityEvent' ], destinations: [ 'siem' ] } ]
  }
}

// Step 6 · The custom table, fed through the Logs Ingestion API.
resource direct 'Microsoft.Insights/dataCollectionRules@2023-03-11' = {
  name: 'dcr-t125-devices'
  location: location
  kind: 'Direct'
  properties: {
    streamDeclarations: {
      'Custom-DeviceGateway_CL': {
        columns: [
          { name: 'TimeGenerated', type: 'datetime' }
          { name: 'DeviceId', type: 'string' }
          { name: 'Ward', type: 'string' }
          { name: 'Event', type: 'string' }
        ]
      }
    }
    destinations: { logAnalytics: dest }
    dataFlows: [
      {
        streams: [ 'Custom-DeviceGateway_CL' ]
        destinations: [ 'siem' ]
        transformKql: 'source'
        outputStream: 'Custom-DeviceGateway_CL'
      }
    ]
  }
}

// Monitoring Metrics Publisher, on this one rule, so the operator can post to it.
resource publisher 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(direct.id, operatorObjectId, 'publisher')
  scope: direct
  properties: {
    principalId: operatorObjectId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '3913510d-42f4-4e42-8a64-420c390055eb')
  }
}

output linuxDcrId string = linux.id
output windowsDcrId string = enableWindows ? windows.id : ''
output customEndpoint string = direct.properties.endpoints.logsIngestion
output customImmutableId string = direct.properties.immutableId
