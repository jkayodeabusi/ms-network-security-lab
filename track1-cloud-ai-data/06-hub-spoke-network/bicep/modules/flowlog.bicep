// VNet flow logs. Deployed into the Network Watcher resource group, so teardown.ps1 removes it by name.
param location string
param name string
param targetVnetId string
param storageId string

resource watcher 'Microsoft.Network/networkWatchers@2024-05-01' existing = { name: 'NetworkWatcher_${location}' }

resource flow 'Microsoft.Network/networkWatchers/flowLogs@2024-05-01' = {
  parent: watcher
  name: name
  location: location
  properties: {
    targetResourceId: targetVnetId
    storageId: storageId
    enabled: true
    format: { type: 'JSON', version: 2 }
    retentionPolicy: { days: 1, enabled: true }
  }
}
