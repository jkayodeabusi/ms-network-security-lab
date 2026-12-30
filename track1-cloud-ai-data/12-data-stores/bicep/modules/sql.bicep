param suffix string
param location string
param adminObjectId string
param identityId string
param tdeKeyUri string
param tdeKeyName string
param enableDefender bool
param workspaceId string

// Step 7 · Entra-only sign-in: there is no SQL password to steal
resource server 'Microsoft.Sql/servers@2023-08-01-preview' = {
  name: 'sql-t112-${suffix}-${take(location, 3)}'
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: { '${identityId}': {} }
  }
  properties: {
    primaryUserAssignedIdentityId: identityId
    keyId: tdeKeyUri
    minimalTlsVersion: '1.2'
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'User'
      login: 'lab-sql-admin'
      sid: adminObjectId
      tenantId: tenant().tenantId
      azureADOnlyAuthentication: true
    }
  }
}

// Step 8 · TDE with our key
resource serverKey 'Microsoft.Sql/servers/keys@2023-08-01-preview' = {
  parent: server
  name: tdeKeyName
  properties: { serverKeyType: 'AzureKeyVault', uri: tdeKeyUri }
}

resource protector 'Microsoft.Sql/servers/encryptionProtector@2023-08-01-preview' = {
  parent: server
  name: 'current'
  properties: { serverKeyType: 'AzureKeyVault', serverKeyName: serverKey.name }
}

resource database 'Microsoft.Sql/servers/databases@2023-08-01-preview' = {
  parent: server
  name: 'orders'
  location: location
  sku: { name: 'Basic', tier: 'Basic' }
  dependsOn: [ protector ]
}

// Step 9 · audit to Log Analytics
resource master 'Microsoft.Sql/servers/databases@2023-08-01-preview' existing = {
  parent: server
  name: 'master'
}

resource auditLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'to-law'
  scope: master
  properties: {
    workspaceId: workspaceId
    logs: [ { category: 'SQLSecurityAuditEvents', enabled: true } ]
  }
  dependsOn: [ database ]
}

resource audit 'Microsoft.Sql/servers/auditingSettings@2023-08-01-preview' = {
  parent: server
  name: 'default'
  properties: { state: 'Enabled', isAzureMonitorTargetEnabled: true }
  dependsOn: [ auditLogs ]
}

// Step 10 · Defender for Azure SQL on this server only
resource threat 'Microsoft.Sql/servers/advancedThreatProtectionSettings@2023-08-01-preview' = if (enableDefender) {
  parent: server
  name: 'Default'
  properties: { state: 'Enabled' }
}

output serverName string = server.name
