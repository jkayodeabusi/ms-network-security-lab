// T1·08 · Steps 2 to 4 at the edge: Front Door Premium, the private origin, the WAF association and the logs.
param prefix string
param suffix string
param location string
param profileName string
param shopId string
param shopHost string
param webPolicyId string
param apiPolicyId string
param enableApi bool
param apiHost string = ''
param workspaceId string

resource profile 'Microsoft.Cdn/profiles@2024-02-01' existing = { name: profileName }

resource endpoint 'Microsoft.Cdn/profiles/afdEndpoints@2024-02-01' = {
  parent: profile
  name: '${prefix}-shop-${suffix}'
  location: 'global'
  properties: { enabledState: 'Enabled' }
}

resource group 'Microsoft.Cdn/profiles/originGroups@2024-02-01' = {
  parent: profile
  name: 'shop'
  properties: {
    loadBalancingSettings: { sampleSize: 4, successfulSamplesRequired: 3 }
    healthProbeSettings: { probePath: '/', probeRequestType: 'HEAD', probeProtocol: 'Https', probeIntervalInSeconds: 100 }
  }
}

// Step 3 · the Private Link origin. The request it raises on the web app must be approved (deploy.ps1 does it).
resource origin 'Microsoft.Cdn/profiles/originGroups/origins@2024-02-01' = {
  parent: group
  name: 'shop'
  properties: {
    hostName: shopHost
    originHostHeader: shopHost
    httpsPort: 443
    enforceCertificateNameCheck: true
    sharedPrivateLinkResource: {
      privateLink: { id: shopId }
      privateLinkLocation: location
      groupId: 'sites'
      requestMessage: '${prefix} front door'
    }
  }
}

resource route 'Microsoft.Cdn/profiles/afdEndpoints/routes@2024-02-01' = {
  parent: endpoint
  name: 'shop'
  dependsOn: [ origin ]
  properties: {
    originGroup: { id: group.id }
    supportedProtocols: [ 'Http', 'Https' ]
    patternsToMatch: [ '/*' ]
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Enabled'
    linkToDefaultDomain: 'Enabled'
  }
}

resource webSecurity 'Microsoft.Cdn/profiles/securityPolicies@2024-02-01' = {
  parent: profile
  name: 'web'
  properties: {
    parameters: {
      type: 'WebApplicationFirewall'
      wafPolicy: { id: webPolicyId }
      associations: [ { domains: [ { id: endpoint.id } ], patternsToMatch: [ '/*' ] } ]
    }
  }
}

// Step 6 · the public API has its own endpoint, so it can have its own WAF policy.
resource apiEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2024-02-01' = if (enableApi) {
  parent: profile
  name: '${prefix}-api-${suffix}'
  location: 'global'
  properties: { enabledState: 'Enabled' }
}

resource apiGroup 'Microsoft.Cdn/profiles/originGroups@2024-02-01' = if (enableApi) {
  parent: profile
  name: 'api'
  properties: { loadBalancingSettings: { sampleSize: 4, successfulSamplesRequired: 3 } }
}

resource apiOrigin 'Microsoft.Cdn/profiles/originGroups/origins@2024-02-01' = if (enableApi) {
  parent: apiGroup
  name: 'apim'
  properties: { hostName: apiHost, originHostHeader: apiHost, httpsPort: 443, enforceCertificateNameCheck: true }
}

resource apiRoute 'Microsoft.Cdn/profiles/afdEndpoints/routes@2024-02-01' = if (enableApi) {
  parent: apiEndpoint
  name: 'api'
  dependsOn: [ apiOrigin ]
  properties: {
    originGroup: { id: apiGroup.id }
    supportedProtocols: [ 'Https' ]
    patternsToMatch: [ '/*' ]
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Disabled'
    linkToDefaultDomain: 'Enabled'
  }
}

resource apiSecurity 'Microsoft.Cdn/profiles/securityPolicies@2024-02-01' = if (enableApi) {
  parent: profile
  name: 'api'
  dependsOn: [ webSecurity ]
  properties: {
    parameters: {
      type: 'WebApplicationFirewall'
      wafPolicy: { id: apiPolicyId }
      associations: [ { domains: [ { id: apiEndpoint.id } ], patternsToMatch: [ '/*' ] } ]
    }
  }
}

resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'waf-logs'
  scope: profile
  properties: {
    workspaceId: workspaceId
    logs: [
      { category: 'FrontDoorWebApplicationFirewallLog', enabled: true }
      { category: 'FrontDoorAccessLog', enabled: true }
    ]
  }
}

output shopUrl string = 'https://${endpoint.properties.hostName}'
output apiUrl string = enableApi ? 'https://${apiEndpoint!.properties.hostName}' : ''
