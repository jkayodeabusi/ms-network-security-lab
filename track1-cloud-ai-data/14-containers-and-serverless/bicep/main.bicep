// T1·14 · Securing AKS, Container Apps and Azure Functions with Defender for Containers
// Resource group scope. COST: AKS nodes, ACR Premium and one private endpoint bill by the hour. Tear down the same day.
param prefix string = 't114'
param location string = resourceGroup().location

@description('Object ID of the Entra group that gets cluster-admin. deploy.ps1 creates it.')
param aksAdminGroupId string

@description('Deny = the admission controls work. Disabled = the break-it.')
@allowed(['Deny', 'Audit', 'Disabled'])
param policyEffect string = 'Deny'

@description('Container Apps front end, webhook function and Logic App.')
param enableServerless bool = true

@description('Puts the Defender sensor on the cluster. deploy.ps1 sets it from EnableDefenderForContainers.')
param enableDefenderSensor bool = false

@description('Public IP range allowed to call the webhook and the Logic App, e.g. x.x.x.x/32. Never commit a real one.')
param allowedCallerCidr string

@description('App registration (client) ID that signs callers in to the function app.')
param webhookClientId string = ''

param nodeVmSize string = 'Standard_D2s_v6'

var suffix = take(uniqueString(resourceGroup().id), 6)

module network 'modules/network.bicep' = {
  name: 'network'
  params: { prefix: prefix, location: location }
}

module registry 'modules/registry.bicep' = {
  name: 'registry'
  params: {
    name: '${prefix}acr${suffix}'
    location: location
    peSubnetId: network.outputs.peSubnetId
    vnetId: network.outputs.vnetId
  }
}

module aks 'modules/aks.bicep' = {
  name: 'aks'
  params: {
    prefix: prefix
    location: location
    subnetId: network.outputs.aksSubnetId
    adminGroupId: aksAdminGroupId
    nodeVmSize: nodeVmSize
    registryName: registry.outputs.name
    enableDefenderSensor: enableDefenderSensor
  }
}

module model 'modules/model-identity.bicep' = {
  name: 'model-identity'
  params: {
    prefix: prefix
    location: location
    storageName: '${prefix}model${suffix}'
    oidcIssuer: aks.outputs.oidcIssuer
  }
}

module policy 'modules/policy.bicep' = {
  name: 'policy'
  params: {
    effect: policyEffect
    registryLoginServer: registry.outputs.loginServer
  }
  dependsOn: [aks]
}

module serverless 'modules/serverless.bicep' = if (enableServerless) {
  name: 'serverless'
  params: {
    prefix: prefix
    suffix: suffix
    location: location
    appsSubnetId: network.outputs.appsSubnetId
    registryName: registry.outputs.name
    allowedCallerCidr: allowedCallerCidr
    webhookClientId: webhookClientId
  }
}

output clusterName string = aks.outputs.name
output registryName string = registry.outputs.name
output loginServer string = registry.outputs.loginServer
output modelStorageName string = model.outputs.storageName
output modelClientId string = model.outputs.clientId
output functionHost string = enableServerless ? serverless!.outputs.functionHost : ''
output logicAppName string = enableServerless ? serverless!.outputs.logicAppName : ''
output containerAppName string = enableServerless ? serverless!.outputs.containerAppName : ''
