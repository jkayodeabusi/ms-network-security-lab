param suffix string
param location string
param operatorObjectId string
param operatorIp string
param enableDefender bool
param malwareCapGb int
param workspaceId string

// Step 1 · Entra ID only: no account keys, no anonymous access, firewall closed
resource account 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stt112${suffix}'
  location: location
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    allowSharedKeyAccess: false
    defaultToOAuthAuthentication: true
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    sasPolicy: { sasExpirationPeriod: '00.01:00:00', expirationAction: 'Block' }
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
      ipRules: [ { value: operatorIp, action: 'Allow' } ]
    }
  }
}

resource blob 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: account
  name: 'default'
  properties: { deleteRetentionPolicy: { enabled: true, days: 7 } }
}

// Step 2 · uploads is the quarantine; only clean files reach ai-ingest
resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [for c in [ 'uploads', 'ai-ingest', 'invoices' ]: {
  parent: blob
  name: c
}]

// Step 3 · invoices can't be changed or deleted for one day (unlocked, so the lab can be torn down)
resource immutability 'Microsoft.Storage/storageAccounts/blobServices/containers/immutabilityPolicies@2023-05-01' = {
  parent: containers[2]
  name: 'default'
  properties: { immutabilityPeriodSinceCreationInDays: 1 }
}

// Step 4 · the AI pipeline's identity can read ai-ingest and nothing else
resource aiIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-t112-ai-pipeline'
  location: location
}

resource aiReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(containers[1].id, aiIdentity.id, 'reader')
  scope: containers[1]
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1') // Storage Blob Data Reader
    principalId: aiIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource operatorData 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(account.id, operatorObjectId, 'blob-owner')
  scope: account
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b') // Storage Blob Data Owner (reads index tags)
    principalId: operatorObjectId
    principalType: 'User'
  }
}

// Step 5 · Defender for Storage on this account only
resource defender 'Microsoft.Security/defenderForStorageSettings@2025-06-01' = if (enableDefender) {
  name: 'current'
  scope: account
  properties: {
    isEnabled: true
    overrideSubscriptionLevelSettings: true
    malwareScanning: {
      onUpload: { isEnabled: true, capGBPerMonth: malwareCapGb }
    }
    sensitiveDataDiscovery: { isEnabled: true }
  }
}

resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'to-law'
  scope: blob
  properties: {
    workspaceId: workspaceId
    logs: [ { categoryGroup: 'allLogs', enabled: true } ]
  }
}

output name string = account.name
