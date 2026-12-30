// T1·12 · Securing Azure Storage, SQL and Key Vault. Resource group scope.
// Defender plans are flags and default to off.
targetScope = 'resourceGroup'

@description('Short unique suffix for global names.')
param suffix string = take(uniqueString(resourceGroup().id), 6)
param location string = resourceGroup().location
@description('Azure SQL can be short of capacity in a region; it may differ from the rest.')
param sqlLocation string = location
@description('Object ID of the person running the lab.')
param operatorObjectId string
@description('Public IP allowed through the storage and vault firewalls.')
param operatorIp string
param enable_defender_storage bool = false
param enable_defender_sql bool = false
@description('Cap for malware scanning, GB per month.')
param malwareCapGb int = 1

module monitoring 'modules/monitoring.bicep' = {
  name: 'monitoring'
  params: { suffix: suffix, location: location }
}

module storage 'modules/storage.bicep' = {
  name: 'storage'
  params: {
    suffix: suffix
    location: location
    operatorObjectId: operatorObjectId
    operatorIp: operatorIp
    enableDefender: enable_defender_storage
    malwareCapGb: malwareCapGb
    workspaceId: monitoring.outputs.workspaceId
  }
}

module keyvault 'modules/keyvault.bicep' = {
  name: 'keyvault'
  params: {
    suffix: suffix
    location: location
    operatorObjectId: operatorObjectId
    operatorIp: operatorIp
    workspaceId: monitoring.outputs.workspaceId
  }
}

module sql 'modules/sql.bicep' = {
  name: 'sql'
  params: {
    suffix: suffix
    location: sqlLocation
    adminObjectId: operatorObjectId
    identityId: keyvault.outputs.sqlIdentityId
    tdeKeyUri: keyvault.outputs.tdeKeyUri
    tdeKeyName: keyvault.outputs.tdeServerKeyName
    enableDefender: enable_defender_sql
    workspaceId: monitoring.outputs.workspaceId
  }
}

output storageAccount string = storage.outputs.name
output keyVault string = keyvault.outputs.name
output sqlServer string = sql.outputs.serverName
output workspace string = monitoring.outputs.workspaceName
