// Step 1 · Three services on one plan, the identity that deploys, and the identity of the responder.
param location string
param tags object
param insightsName string
param deploySubject string
param responderSubject string

var websiteContributor = 'de139f84-1756-47ae-9be6-808fbbe84772'
var monitoringReader = '43d0d8ad-25c7-4714-9337-8ba259a9fe05'
var roles = ['shop', 'seats', 'mailer']
var names = [for r in roles: 'app-t219-${r}-${uniqueString(resourceGroup().id)}']

resource insights 'Microsoft.Insights/components@2020-02-02' existing = { name: insightsName }

resource plan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: 'plan-t219'
  location: location
  tags: tags
  kind: 'linux'
  sku: { name: 'P0v3', capacity: 1 }
  properties: { reserved: true }
}

resource app 'Microsoft.Web/sites@2024-04-01' = [for (r, i) in roles: {
  name: names[i]
  location: location
  tags: tags
  kind: 'app,linux'
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'NODE|24-lts'
      alwaysOn: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      appSettings: [
        { name: 'ROLE', value: r }
        { name: 'SEATS_URL', value: 'https://${names[1]}.azurewebsites.net' }
        { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: insights.properties.ConnectionString }
        { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'false' }
      ]
    }
  }
}]

resource who 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = [for w in ['deploy', 'responder']: {
  name: 'id-t219-${w}'
  location: location
  tags: tags
}]

resource trust 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2024-11-30' = [for (s, i) in [deploySubject, responderSubject]: {
  parent: who[i]
  name: 'github'
  properties: { issuer: 'https://token.actions.githubusercontent.com', subject: s, audiences: ['api://AzureADTokenExchange'] }
}]

// Both may manage the three apps. For the responder that is a decision: it can restart, so somebody has to say when.
resource manage 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for i in range(0, 6): {
  scope: app[i % 3]
  name: guid(app[i % 3].id, who[i / 3].id, websiteContributor)
  properties: {
    principalId: who[i / 3].properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', websiteContributor)
  }
}]

resource read 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: insights
  name: guid(insights.id, 'responder', monitoringReader)
  properties: {
    principalId: who[1].properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', monitoringReader)
  }
}

output appNames object = { shop: app[0].name, seats: app[1].name, mailer: app[2].name }
output deployClientId string = who[0].properties.clientId
output responderClientId string = who[1].properties.clientId
