// T2·09 Step 3 · the build's identity. It has NO Azure role at all: its only right is Feed Reader in Azure DevOps.
targetScope = 'subscription'
param location string = 'eastus2'
param resourceGroupName string = 'rg-t209-orrin'
@description('The subject GitHub sends for main in the product repo. deploy.ps1 asks GitHub for it.')
param buildSubject string

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupName
  location: location
  tags: { lab: 'ms-security-lab-t209', safeToDelete: 'yes' }
}
module id 'identity.bicep' = {
  scope: rg
  params: { location: location, buildSubject: buildSubject }
}
output clientId string = id.outputs.clientId
output principalId string = id.outputs.principalId
output tenantId string = id.outputs.tenantId
