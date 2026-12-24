// Steps 2 and 3 · The app, its staging slot, and the two settings that make a swap wait for a healthy build.
param location string
param tags object
param planSku string
param warmupStatuses string
param appIdentityId string
param appClientId string
param deployPrincipalId string
param flagsEndpoint string

var websiteContributor = 'de139f84-1756-47ae-9be6-808fbbe84772'
var name = 'app-t208-checkout-${uniqueString(resourceGroup().id)}'

// The same settings on both slots. A setting that differs between slots must be a slot setting, or it moves in the swap.
var commonSettings = [
  { name: 'AZURE_CLIENT_ID', value: appClientId }
  { name: 'FLAGS_ENDPOINT', value: flagsEndpoint }
  { name: 'REFRESH_SECONDS', value: '30' }
  { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'false' }
  { name: 'WEBSITE_SWAP_WARMUP_PING_PATH', value: '/ready' }
]
// THE ONE SETTING: without it, any answer counts as warmed up, even a 500 (facts S4, S5)
var warmupGate = empty(warmupStatuses) ? [] : [{ name: 'WEBSITE_SWAP_WARMUP_PING_STATUSES', value: warmupStatuses }]

var identity = { type: 'UserAssigned', userAssignedIdentities: { '${appIdentityId}': {} } }
var siteConfig = {
  linuxFxVersion: 'NODE|24-lts'
  appCommandLine: ''   // package.json's start script runs the app. A fixed command would crash-loop both slots until the first deploy
  alwaysOn: true
  minTlsVersion: '1.2'
  ftpsState: 'Disabled'
  healthCheckPath: '/ready'
}

resource plan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: 'plan-t208'
  location: location
  tags: tags
  kind: 'linux'
  sku: { name: planSku, capacity: 1 }
  properties: { reserved: true }
}

resource app 'Microsoft.Web/sites@2024-04-01' = {
  name: name
  location: location
  tags: tags
  kind: 'app,linux'
  identity: identity
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: union(siteConfig, { appSettings: concat(commonSettings, warmupGate, [{ name: 'SLOT_NAME', value: 'production' }]) })
  }
}

resource stickySettings 'Microsoft.Web/sites/config@2024-04-01' = {
  parent: app
  name: 'slotConfigNames'
  properties: { appSettingNames: ['SLOT_NAME'] }
}

resource staging 'Microsoft.Web/sites/slots@2024-04-01' = {
  parent: app
  name: 'staging'
  location: location
  tags: tags
  kind: 'app,linux'
  identity: identity
  dependsOn: [stickySettings]
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: union(siteConfig, { appSettings: concat(commonSettings, warmupGate, [{ name: 'SLOT_NAME', value: 'staging' }]) })
  }
}

// The pipeline may manage this one app and its slots. Not the plan, not the resource group.
resource release 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: app
  name: guid(app.id, deployPrincipalId, websiteContributor)
  properties: {
    principalId: deployPrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', websiteContributor)
  }
}

// Step 4 · What "production is unhealthy" means, written down. Azure Pipelines can ask this rule before a stage (facts G2).
resource errors 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-t208-checkout-5xx'
  location: 'global'
  tags: tags
  properties: {
    description: 'Checkout answered 5xx more than 5 times in 5 minutes'
    severity: 1
    enabled: true
    scopes: [app.id]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        { criterionType: 'StaticThresholdCriterion', name: 'http5xx', metricName: 'Http5xx', operator: 'GreaterThan', threshold: 5, timeAggregation: 'Total' }
      ]
    }
  }
}

output appName string = app.name
output productionHost string = app.properties.defaultHostName
output stagingHost string = staging.properties.defaultHostName
