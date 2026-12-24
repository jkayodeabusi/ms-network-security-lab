// T2·01 Step 6 · where GitHub Enterprise streams its audit log: one event hub, one send-only key.
// COST: an Event Hubs Standard namespace bills by the hour while it exists. Delete the resource group when you're done.
targetScope = 'resourceGroup'

@description('Azure region for the namespace.')
param location string = resourceGroup().location

@description('Prefix for the namespace name; a unique suffix is added.')
@maxLength(20)
param prefix string = 'ehns-ghaudit'

@description('How many days the event hub keeps events if the reader is down. Standard allows up to 7.')
@minValue(1)
@maxValue(7)
param retentionDays int = 7

var tags = { lab: 'ms-security-lab-t201' }

resource ns 'Microsoft.EventHub/namespaces@2024-01-01' = {
  name: '${prefix}-${uniqueString(resourceGroup().id)}'
  location: location
  tags: tags
  sku: { name: 'Standard', tier: 'Standard', capacity: 1 }
  properties: {
    minimumTlsVersion: '1.2'
    disableLocalAuth: false // GitHub's stream signs in with a connection string (facts A4), so SAS has to stay on
  }
}

resource hub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: ns
  name: 'github-audit'
  properties: {
    partitionCount: 2
    retentionDescription: { cleanupPolicy: 'Delete', retentionTimeInHours: retentionDays * 24 }
  }
}

// Send only, and only on this hub: a leaked key can add events, never read them.
resource sendOnly 'Microsoft.EventHub/namespaces/eventhubs/authorizationRules@2024-01-01' = {
  parent: hub
  name: 'github-send'
  properties: { rights: ['Send'] }
}

// The SIEM reads through its own consumer group (Sentinel is T1·25's job).
resource siem 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2024-01-01' = {
  parent: hub
  name: 'siem'
}

output eventHubName string = hub.name
output namespaceName string = ns.name
output keyLocation string = 'Portal > Event Hubs namespace > Event Hubs > ${hub.name} > Shared access policies > ${sendOnly.name}'
