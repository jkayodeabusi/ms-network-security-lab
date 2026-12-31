// T1·09 · Removing Public Access to Azure PaaS with Private Endpoints and Network Security Perimeter
//
// COST while it exists (list prices checked 2026-12-30): about $0.47 an hour with AI Search Basic on,
// about $0.37 with it off. The optional DNS Private Resolver adds $180 a month (about $0.25 an hour).
// Tear it down the same day (scripts/teardown.ps1).
//
// stage = 'before' : only the storage account, open the way the scanner found it (made-up data).
// stage = 'after'  : the fix.
targetScope = 'resourceGroup'

@allowed(['before', 'after'])
param stage string = 'after'
param location string = resourceGroup().location
param sshPublicKey string = ''
param operatorId string
param operatorName string
param vmSize string = 'Standard_F1als_v7'
param enableSearch bool = false
param enableResolver bool = false
@description('Your public IP, the only address allowed to manage the search service. Needed when enableSearch is true.')
param operatorIp string = ''

var suffix = uniqueString(resourceGroup().id)
var storageName = 'stt109${suffix}'
var otherName = 'stother${suffix}'
var blobContributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
var blobReader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
var searchServiceContributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7ca78c08-252a-4471-8644-bb5ff32d4ba0')
var searchDataContributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '8ebe5a00-799e-43f5-93ac-243d3dce84a7')
var closed = stage == 'after'

// Step 1 · The records. Closed: no public network, no shared keys, no anonymous reads.
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageName
  location: location
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    publicNetworkAccess: closed ? 'Disabled' : 'Enabled'
    allowBlobPublicAccess: !closed
    allowSharedKeyAccess: false
    networkAcls: { defaultAction: closed ? 'Deny' : 'Allow', bypass: 'None' }
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storage
  name: 'default'
}

resource records 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'records'
  properties: { publicAccess: closed ? 'None' : 'Blob' }
}

resource operatorBlob 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: storage
  name: guid(storage.id, operatorId, blobContributor)
  properties: { roleDefinitionId: blobContributor, principalId: operatorId }
}

// Stands in for "somebody else's storage account", the place data would be copied out to.
resource other 'Microsoft.Storage/storageAccounts@2023-05-01' = if (closed) {
  name: otherName
  location: location
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
  }
}

resource sql 'Microsoft.Sql/servers@2023-08-01-preview' = if (closed) {
  name: 'sql-t109-${suffix}'
  location: location
  properties: {
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Disabled'
    administrators: {
      administratorType: 'ActiveDirectory'
      azureADOnlyAuthentication: true
      login: operatorName
      sid: operatorId
      tenantId: subscription().tenantId
      principalType: 'User'
    }
  }
}

resource database 'Microsoft.Sql/servers/databases@2023-08-01-preview' = if (closed) {
  parent: sql
  name: 'sqldb-scores'
  location: location
  sku: { name: 'Basic', tier: 'Basic' }
}

resource vault 'Microsoft.KeyVault/vaults@2023-07-01' = if (closed) {
  name: 'kv-t109-${suffix}'
  location: location
  properties: {
    tenantId: subscription().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: true
    softDeleteRetentionInDays: 7
    publicNetworkAccess: 'disabled'
    networkAcls: { defaultAction: 'Deny', bypass: 'None' }
  }
}

module network 'modules/network.bicep' = if (closed) {
  name: 'network'
  params: { location: location, allowedStorageIds: [storage.id] }
}

module probe 'modules/probe-vm.bicep' = if (closed) {
  name: 'vm-t109-probe'
  params: {
    name: 'vm-t109-probe'
    location: location
    subnetId: network!.outputs.probeSubnetId
    sshPublicKey: sshPublicKey
    vmSize: vmSize
  }
}

// The probe VM writes the made-up file from inside the network, because nothing outside can any more.
resource probeBlob 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (closed) {
  scope: storage
  name: guid(storage.id, 'vm-t109-probe', blobContributor)
  properties: {
    roleDefinitionId: blobContributor
    principalId: probe!.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}

// Steps 2 and 3 · Private endpoints and private DNS
module peBlob 'modules/private-endpoint.bicep' = if (closed) {
  name: 'pe-blob'
  params: {
    name: 'blob'
    location: location
    subnetId: network!.outputs.endpointSubnetId
    vnetId: network!.outputs.vnetId
    targetId: storage.id
    groupId: 'blob'
    zoneName: 'privatelink.blob.${environment().suffixes.storage}'
  }
}

module peSql 'modules/private-endpoint.bicep' = if (closed) {
  name: 'pe-sql'
  params: {
    name: 'sql'
    location: location
    subnetId: network!.outputs.endpointSubnetId
    vnetId: network!.outputs.vnetId
    targetId: sql.id
    groupId: 'sqlServer'
    zoneName: 'privatelink${environment().suffixes.sqlServerHostname}'
  }
}

module peVault 'modules/private-endpoint.bicep' = if (closed) {
  name: 'pe-vault'
  params: {
    name: 'vault'
    location: location
    subnetId: network!.outputs.endpointSubnetId
    vnetId: network!.outputs.vnetId
    targetId: vault.id
    groupId: 'vault'
    zoneName: 'privatelink.vaultcore.azure.net'
  }
}

// Step 5
module score 'modules/private-link-service.bicep' = if (closed) {
  name: 'private-link-service'
  params: {
    location: location
    apiSubnetId: network!.outputs.apiSubnetId
    plsSubnetId: network!.outputs.plsSubnetId
    sshPublicKey: sshPublicKey
    vmSize: vmSize
  }
}

// Step 6
module perimeter 'modules/perimeter.bicep' = if (closed) {
  name: 'perimeter'
  params: { location: location, resourceIds: [storage.id, vault.id] }
}

// Step 7 · AI beat: the search service indexes the records over its own private endpoint into storage.
resource search 'Microsoft.Search/searchServices@2023-11-01' = if (closed && enableSearch) {
  name: 'srch-t109-${suffix}'
  location: location
  sku: { name: 'basic' }
  identity: { type: 'SystemAssigned' }
  properties: {
    disableLocalAuth: true
    publicNetworkAccess: 'enabled'
    networkRuleSet: { ipRules: [{ value: operatorIp }] }
  }
}

resource sharedLink 'Microsoft.Search/searchServices/sharedPrivateLinkResources@2023-11-01' = if (closed && enableSearch) {
  parent: search
  name: 'spl-records'
  properties: {
    privateLinkResourceId: storage.id
    groupId: 'blob'
    requestMessage: 'T1-09 search indexer'
  }
}

resource searchReads 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (closed && enableSearch) {
  scope: storage
  name: guid(storage.id, 'srch-t109', blobReader)
  properties: {
    roleDefinitionId: blobReader
    principalId: search!.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource operatorSearchService 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (closed && enableSearch) {
  scope: search
  name: guid(resourceGroup().id, operatorId, searchServiceContributor)
  properties: { roleDefinitionId: searchServiceContributor, principalId: operatorId }
}

resource operatorSearchData 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (closed && enableSearch) {
  scope: search
  name: guid(resourceGroup().id, operatorId, searchDataContributor)
  properties: { roleDefinitionId: searchDataContributor, principalId: operatorId }
}

// Step 8 (optional) · The address an on-premises DNS server would forward to.
resource resolver 'Microsoft.Network/dnsResolvers@2022-07-01' = if (closed && enableResolver) {
  name: 'dnspr-t109'
  location: location
  properties: { virtualNetwork: { id: network!.outputs.vnetId } }
}

resource inbound 'Microsoft.Network/dnsResolvers/inboundEndpoints@2022-07-01' = if (closed && enableResolver) {
  parent: resolver
  name: 'in'
  location: location
  properties: {
    ipConfigurations: [{ subnet: { id: network!.outputs.resolverSubnetId }, privateIpAllocationMethod: 'Dynamic' }]
  }
}

output storageName string = storage.name
output otherStorageName string = closed ? other.name : ''
output sqlName string = closed ? sql.name : ''
output vaultName string = closed ? vault.name : ''
output searchName string = closed && enableSearch ? search.name : ''
