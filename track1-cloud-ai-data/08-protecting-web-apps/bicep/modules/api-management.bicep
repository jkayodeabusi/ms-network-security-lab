// T1·08 · Step 6: the public API in API Management. Behind a flag: it bills by the hour.
param prefix string
param suffix string
param location string
param publisherEmail string
param frontDoorId string

@description('BasicV2 deploys in minutes. Consumption cannot do rate-limit-by-key.')
@allowed([ 'BasicV2', 'Developer' ])
param sku string = 'BasicV2'

@secure()
@description('Base64 key that signs the lab test tokens. A lab shortcut: in production validate tokens from Microsoft Entra ID.')
param jwtKey string

@description('Calls per minute for one token subject.')
param callsPerMinute int = 20

resource apim 'Microsoft.ApiManagement/service@2024-05-01' = {
  name: '${prefix}-apim-${suffix}'
  location: location
  sku: { name: sku, capacity: 1 }
  properties: { publisherEmail: publisherEmail, publisherName: 'T1-08 lab' }
}

resource key 'Microsoft.ApiManagement/service/namedValues@2024-05-01' = {
  parent: apim
  name: 'jwt-key'
  properties: { displayName: 'jwt-key', value: jwtKey, secret: true }
}

resource fdid 'Microsoft.ApiManagement/service/namedValues@2024-05-01' = {
  parent: apim
  name: 'front-door-id'
  properties: { displayName: 'front-door-id', value: frontDoorId }
}

resource api 'Microsoft.ApiManagement/service/apis@2024-05-01' = {
  parent: apim
  name: 'catalogue'
  properties: { displayName: 'Catalogue', path: 'catalogue', protocols: [ 'https' ], subscriptionRequired: false }
}

resource op 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = {
  parent: api
  name: 'prices'
  properties: { displayName: 'Prices', method: 'GET', urlTemplate: '/prices' }
}

// Step 6 · only our Front Door, only a valid token, and a limit per caller (not per IP address).
resource policy 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = {
  parent: api
  name: 'policy'
  dependsOn: [ key, fdid, op ]
  properties: {
    format: 'rawxml'
    value: replace(loadTextContent('api-policy.xml'), '__CALLS__', string(callsPerMinute))
  }
}

output host string = replace(apim.properties.gatewayUrl, 'https://', '')
output name string = apim.name
