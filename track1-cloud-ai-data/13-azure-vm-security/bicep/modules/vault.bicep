// Step 4 · The vault. Immutability is on but UNLOCKED, so the lab can be torn down.
// In production you lock it, and you cannot unlock it again.
param location string
param tags object

resource vault 'Microsoft.RecoveryServices/vaults@2024-04-01' = {
  name: 'rsv-t113-${uniqueString(resourceGroup().id)}'
  location: location
  tags: tags
  sku: { name: 'RS0', tier: 'Standard' }
  properties: {
    publicNetworkAccess: 'Enabled'
    securitySettings: {
      immutabilitySettings: { state: 'Unlocked' }
      softDeleteSettings: { softDeleteState: 'Enabled', softDeleteRetentionPeriodInDays: 14 }
    }
  }
}

output vaultName string = vault.name
