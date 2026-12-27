// Film posters. The site reads them with its own identity.
param location string = resourceGroup().location
resource posters 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stposters${uniqueString(resourceGroup().id)}'
  location: location
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: { allowBlobPublicAccess: false, supportsHttpsTrafficOnly: true, minimumTlsVersion: 'TLS1_2' }
}
