// The AI beat - an endpoint with no model deployment, so it has nothing to meter.
param location string
param aiName string
param keyAuth bool

resource ai 'Microsoft.CognitiveServices/accounts@2024-10-01' = {
  name: aiName
  location: location
  tags: { lab: 't1-24' }
  kind: 'AIServices'
  sku: { name: 'S0' }
  identity: { type: 'SystemAssigned' }
  properties: {
    customSubDomainName: aiName
    publicNetworkAccess: 'Enabled'
    disableLocalAuth: !keyAuth
  }
}
