// T1·08 · Protecting Public Web Apps on Azure with Front Door WAF and DDoS Protection
// Steps 2 to 6 of guide/click-through.md. Step 1 is a decision, Step 7 (DDoS) is a flag.
// COST: Front Door Premium has a monthly base fee billed by the hour. Tear down the same day.
targetScope = 'resourceGroup'

param prefix string = 't108'
param location string = resourceGroup().location

param lockOrigin bool = true
param originRules bool = true
param allowedCountries array = []
param loginPerMinute int = 100

param enablePortal bool = false
param enableApi bool = false
param enableDdosIp bool = false

@allowed([ 'Detection', 'Prevention' ])
param gatewayWafMode string = 'Detection'

param publisherEmail string = ''
@secure()
param jwtKey string = ''
@secure()
param certPfxBase64 string = ''
@secure()
param certPassword string = ''

var suffix = take(uniqueString(resourceGroup().id), 6)

module obs 'modules/observability.bicep' = {
  name: 'observability'
  params: { prefix: prefix, location: location }
}

// The profile comes first: the shop's second lock needs its Front Door ID.
resource profile 'Microsoft.Cdn/profiles@2024-02-01' = {
  name: '${prefix}-afd'
  location: 'global'
  sku: { name: 'Premium_AzureFrontDoor' }
}

module origins 'modules/origins.bicep' = {
  name: 'origins'
  params: {
    prefix: prefix
    location: location
    suffix: suffix
    frontDoorId: profile.properties.frontDoorId
    lockOrigin: lockOrigin
    originRules: originRules
  }
}

module waf 'modules/waf-frontdoor.bicep' = {
  name: 'waf'
  params: { prefix: prefix, allowedCountries: allowedCountries, loginPerMinute: loginPerMinute }
}

module api 'modules/api-management.bicep' = if (enableApi) {
  name: 'api'
  params: {
    prefix: prefix
    suffix: suffix
    location: location
    publisherEmail: publisherEmail
    frontDoorId: profile.properties.frontDoorId
    jwtKey: jwtKey
  }
}

module edge 'modules/frontdoor.bicep' = {
  name: 'edge'
  params: {
    prefix: prefix
    suffix: suffix
    location: location
    profileName: profile.name
    shopId: origins.outputs.shopId
    shopHost: origins.outputs.shopHost
    webPolicyId: waf.outputs.webPolicyId
    apiPolicyId: waf.outputs.apiPolicyId
    enableApi: enableApi
    apiHost: enableApi ? api!.outputs.host : ''
    workspaceId: obs.outputs.workspaceId
  }
}

module gateway 'modules/portal-gateway.bicep' = if (enablePortal) {
  name: 'gateway'
  params: {
    prefix: prefix
    suffix: suffix
    location: location
    planId: origins.outputs.planId
    workspaceId: obs.outputs.workspaceId
    mode: gatewayWafMode
    enableDdosIp: enableDdosIp
    certPfxBase64: certPfxBase64
    certPassword: certPassword
  }
}

output shopUrl string = edge.outputs.shopUrl
output shopDirectUrl string = 'https://${origins.outputs.shopHost}'
output shopAppName string = split(origins.outputs.shopHost, '.')[0]
output shopAppId string = origins.outputs.shopId
output apiUrl string = edge.outputs.apiUrl
output apiDirectUrl string = enableApi ? 'https://${api!.outputs.host}' : ''
output portalUrl string = enablePortal ? gateway!.outputs.portalUrl : ''
output portalDirectUrl string = enablePortal ? 'https://${gateway!.outputs.portalAppHost}' : ''
output workspaceName string = obs.outputs.workspaceName
