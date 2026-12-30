// T1·08 · Steps 3 and 5: the App Service plan and the shop. deploy.ps1 -OriginOnly redeploys just this file.
param prefix string
param location string
param suffix string
param frontDoorId string
param lockOrigin bool
param originRules bool

// Private endpoints need Basic or higher.
resource plan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: '${prefix}-plan'
  location: location
  kind: 'linux'
  sku: { name: 'B1' }
  properties: { reserved: true }
}

module shop 'web-app.bicep' = {
  name: 'shop'
  params: {
    name: '${prefix}-shop-${suffix}'
    location: location
    planId: plan.id
    title: 'T1-08 shop'
    publicAccess: !lockOrigin
    restrict: originRules
    allowRules: [
      {
        name: 'only-our-front-door'
        priority: 100
        action: 'Allow'
        tag: 'ServiceTag'
        ipAddress: 'AzureFrontDoor.Backend'
        headers: { 'x-azure-fdid': [ frontDoorId ] }
      }
    ]
  }
}

output planId string = plan.id
output shopId string = shop.outputs.id
output shopHost string = shop.outputs.hostName
