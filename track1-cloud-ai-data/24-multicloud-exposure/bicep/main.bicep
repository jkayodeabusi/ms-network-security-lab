// T1-24 - the Azure end of the path: a storage account holding made-up subscriber data,
// and (optionally) an AI endpoint that answers from the internet with a key.
targetScope = 'subscription'

param location string
param workRg string
param storageName string
param aiName string
param deployAiEndpoint bool = true
// The fix for the storage end. false = account keys stop working, Entra ID only.
param allowSharedKey bool = true
// The fix for the AI end.
param aiKeyAuth bool = true

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: workRg
  location: location
  tags: { lab: 't1-24' }
}

module storage 'modules/storage.bicep' = {
  scope: rg
  name: 't124-storage'
  params: { location: location, storageName: storageName, allowSharedKey: allowSharedKey }
}

module ai 'modules/ai.bicep' = if (deployAiEndpoint) {
  scope: rg
  name: 't124-ai'
  params: { location: location, aiName: aiName, keyAuth: aiKeyAuth }
}
