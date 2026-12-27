// Film posters. Quick fix: let everybody read them.
param location string = resourceGroup().location
resource posters 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stposters${uniqueString(resourceGroup().id)}'
  location: location
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: { allowBlobPublicAccess: true, supportsHttpsTrafficOnly: false, minimumTlsVersion: 'TLS1_2' }
}
