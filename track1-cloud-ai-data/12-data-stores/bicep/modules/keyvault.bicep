param suffix string
param location string
param operatorObjectId string
param operatorIp string
param workspaceId string

// Step 6 · RBAC, firewall, purge protection
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: 'kv-t112-${suffix}'
  location: location
  properties: {
    tenantId: tenant().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 7
    enablePurgeProtection: true // cannot be turned off later
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices' // Azure SQL needs this for the TDE key
      ipRules: [ { value: '${operatorIp}/32' } ]
    }
  }
}

resource tdeKey 'Microsoft.KeyVault/vaults/keys@2023-07-01' = {
  parent: vault
  name: 'sql-tde'
  properties: { kty: 'RSA', keySize: 3072, keyOps: [ 'wrapKey', 'unwrapKey' ] }
}

resource sqlIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-t112-sql'
  location: location
}

resource sqlCrypto 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(tdeKey.id, sqlIdentity.id, 'crypto')
  scope: tdeKey
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'e147488a-f6f5-4113-8e2d-b22465e65bf6') // Key Vault Crypto Service Encryption User
    principalId: sqlIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource operatorSecrets 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(vault.id, operatorObjectId, 'secrets')
  scope: vault
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'b86a8fe4-44ce-4948-aee5-eccb2c155cd7') // Key Vault Secrets Officer
    principalId: operatorObjectId
    principalType: 'User'
  }
}

resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'to-law'
  scope: vault
  properties: {
    workspaceId: workspaceId
    logs: [ { categoryGroup: 'audit', enabled: true } ]
  }
}

output name string = vault.name
output sqlIdentityId string = sqlIdentity.id
output tdeKeyUri string = tdeKey.properties.keyUriWithVersion
output tdeServerKeyName string = '${vault.name}_${tdeKey.name}_${last(split(tdeKey.properties.keyUriWithVersion, '/'))}'
