// T1·11 · The estate before governance: what the audit finds. Entra-only SQL, so no password exists.
param location string = resourceGroup().location
param suffix string = uniqueString(resourceGroup().id)
param adminLogin string
param adminObjectId string

resource legacy 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 't111old${suffix}'
  location: location
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: { allowBlobPublicAccess: true, minimumTlsVersion: 'TLS1_2', supportsHttpsTrafficOnly: true }
}

resource sql 'Microsoft.Sql/servers@2023-08-01-preview' = {
  name: 't111-sql-${suffix}'
  location: location
  properties: {
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Disabled'
    administrators: {
      administratorType: 'ActiveDirectory'
      azureADOnlyAuthentication: true
      principalType: 'User'
      login: adminLogin
      sid: adminObjectId
      tenantId: tenant().tenantId
    }
  }
}

resource ai 'Microsoft.CognitiveServices/accounts@2024-10-01' = {
  name: 't111-ai-${suffix}'
  location: location
  kind: 'AIServices'
  sku: { name: 'S0' }
  properties: { customSubDomainName: 't111-ai-${suffix}' }
}

resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 't111-logs-${suffix}'
  location: location
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
