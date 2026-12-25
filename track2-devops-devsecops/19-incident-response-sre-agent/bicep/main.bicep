// T2·19 · One resource group: three small services, one place for their traces, an alert, a workbook, and two identities.
targetScope = 'subscription'

param location string

@description('Application Insights can live elsewhere. The Observability Agent works only in some regions.')
param dataLocation string
param resourceGroupName string

@description('What GitHub sends for the environment production.')
param deploySubject string

@description('What GitHub sends for the environment responder.')
param responderSubject string

@description('PAID while it exists: 4 agent units an hour, day and night, plus every answer. Off by default.')
param enableSreAgent bool = false

var tags = { lab: 'ms-security-lab-t219', safeToDelete: 'yes' }

resource rg 'Microsoft.Resources/resourceGroups@2024-11-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

module watch 'modules/watch.bicep' = {
  scope: rg
  name: 't219-watch'
  params: { location: dataLocation, tags: tags }
}

module apps 'modules/apps.bicep' = {
  scope: rg
  name: 't219-apps'
  params: {
    location: location
    tags: tags
    insightsName: watch.outputs.insightsName
    deploySubject: deploySubject
    responderSubject: responderSubject
  }
}

module agent 'modules/sre-agent.bicep' = if (enableSreAgent) {
  scope: rg
  name: 't219-sre-agent'
  params: { location: location, tags: tags, insightsName: watch.outputs.insightsName, groupId: rg.id }
}

output insightsAppId string = watch.outputs.insightsAppId
output insightsName string = watch.outputs.insightsName
output appNames object = apps.outputs.appNames
output deployClientId string = apps.outputs.deployClientId
output responderClientId string = apps.outputs.responderClientId
output tenantId string = subscription().tenantId
