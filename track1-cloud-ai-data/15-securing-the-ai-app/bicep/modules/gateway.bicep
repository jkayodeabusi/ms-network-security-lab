// AI Gateway: API Management in front of the model, plus the billing lookup the app is allowed to call.
param location string
param apimName string
param publisherEmail string
param aiAccountName string
param tokensPerMinute int
param scopeBillingToCaller bool
param enableGatewayControls bool

resource account 'Microsoft.CognitiveServices/accounts@2025-06-01' existing = {
  name: aiAccountName
}

resource apim 'Microsoft.ApiManagement/service@2024-05-01' = {
  name: apimName
  location: location
  sku: { name: 'Developer', capacity: 1 }
  identity: { type: 'SystemAssigned' } // Step 1 · the gateway's own identity
  properties: {
    publisherEmail: publisherEmail
    publisherName: 'Tideline Mobile lab'
  }
}

// Cognitive Services User: call the model and the content safety endpoint. No keys anywhere.
var cognitiveServicesUser = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a97b65f3-24c7-4388-baec-2e87135dc908')
resource role 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: account
  name: guid(account.id, apim.id, cognitiveServicesUser)
  properties: {
    roleDefinitionId: cognitiveServicesUser
    principalId: apim.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource modelBackend 'Microsoft.ApiManagement/service/backends@2024-05-01' = {
  parent: apim
  name: 'model'
  properties: {
    protocol: 'http'
    url: 'https://${aiAccountName}.openai.azure.com/openai/v1'
  }
}

resource safetyBackend 'Microsoft.ApiManagement/service/backends@2025-09-01-preview' = {
  parent: apim
  name: 'content-safety'
  properties: {
    protocol: 'http'
    url: 'https://${aiAccountName}.cognitiveservices.azure.com'
    credentials: {
      #disable-next-line BCP037
      managedIdentity: { resource: 'https://cognitiveservices.azure.com' }
    }
  }
}

resource chatApi 'Microsoft.ApiManagement/service/apis@2024-05-01' = {
  parent: apim
  name: 'chat'
  properties: {
    displayName: 'Tideline chat model'
    path: 'openai/v1'
    protocols: [ 'https' ]
    subscriptionRequired: true
    serviceUrl: 'https://${aiAccountName}.openai.azure.com/openai/v1'
  }
}

resource chatOperation 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = {
  parent: chatApi
  name: 'chat-completions'
  properties: { displayName: 'Chat completions', method: 'POST', urlTemplate: '/chat/completions' }
}

resource chatPolicy 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = {
  parent: chatApi
  name: 'policy'
  properties: {
    format: 'rawxml'
    value: enableGatewayControls ? replace(loadTextContent('../policies/chat.xml'), '__TPM__', string(tokensPerMinute)) : loadTextContent('../policies/chat-before.xml')
  }
  dependsOn: [ modelBackend, safetyBackend, role, chatOperation ]
}

resource billingApi 'Microsoft.ApiManagement/service/apis@2024-05-01' = {
  parent: apim
  name: 'billing'
  properties: { displayName: 'Tideline billing', path: 'billing', protocols: [ 'https' ], subscriptionRequired: true }
}

resource billingOperation 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = {
  parent: billingApi
  name: 'get-bill'
  properties: {
    displayName: 'Get the latest bill'
    method: 'GET'
    urlTemplate: '/{customerId}'
    templateParameters: [ { name: 'customerId', type: 'string', required: true } ]
  }
}

resource billingPolicy 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = {
  parent: billingApi
  name: 'policy'
  properties: {
    format: 'rawxml'
    value: replace(loadTextContent('../policies/billing.xml'), '__SCOPE__', scopeBillingToCaller ? 'true' : 'false')
  }
  dependsOn: [ billingOperation ]
}

// One subscription per signed-in customer. A lab stand-in for a real customer sign-in: the README says so.
resource product 'Microsoft.ApiManagement/service/products@2024-05-01' = {
  parent: apim
  name: 'customer-app'
  properties: { displayName: 'Customer app', subscriptionRequired: true, approvalRequired: false, state: 'published' }
}

resource productApis 'Microsoft.ApiManagement/service/products/apis@2024-05-01' = [for api in [ 'chat', 'billing' ]: {
  parent: product
  name: api
  dependsOn: [ chatApi, billingApi ]
}]

resource customers 'Microsoft.ApiManagement/service/subscriptions@2024-05-01' = [for id in [ 'C-1001', 'C-1002' ]: {
  parent: apim
  name: toLower(id)
  properties: { displayName: id, scope: product.id, state: 'active' }
}]

output apimName string = apim.name
output gatewayUrl string = apim.properties.gatewayUrl
