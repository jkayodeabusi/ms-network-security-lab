// T1·08 · Step 4: the partner portal behind Application Gateway WAF_v2. Behind a flag: it bills by the hour.
param prefix string
param suffix string
param location string
param planId string
param workspaceId string

@allowed([ 'Detection', 'Prevention' ])
param mode string = 'Detection'

@description('DDoS IP Protection on the gateway public IP. Billed per hour. DDoS Network Protection is not deployed by this lab.')
param enableDdosIp bool = false

@secure()
param certPfxBase64 string
@secure()
param certPassword string

var gwName = '${prefix}-gw'
var gwId = resourceId('Microsoft.Network/applicationGateways', gwName)

resource pip 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: '${prefix}-gw-ip'
  location: location
  sku: { name: 'Standard' }
  properties: {
    publicIPAllocationMethod: 'Static'
    dnsSettings: { domainNameLabel: toLower('${prefix}-portal-${suffix}') }
    ddosSettings: { protectionMode: enableDdosIp ? 'Enabled' : 'VirtualNetworkInherited' }
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: '${prefix}-vnet'
  location: location
  properties: {
    addressSpace: { addressPrefixes: [ '10.108.0.0/16' ] }
    subnets: [ { name: 'gateway', properties: { addressPrefix: '10.108.0.0/24' } } ]
  }
}

// The portal app accepts the gateway's public IP and nothing else.
module portal 'web-app.bicep' = {
  name: 'portal'
  params: {
    name: '${prefix}-portal-${suffix}'
    location: location
    planId: planId
    title: 'T1-08 partner portal'
    publicAccess: true
    restrict: true
    allowRules: [ { name: 'only-the-gateway', priority: 100, action: 'Allow', ipAddress: '${pip.properties.ipAddress}/32' } ]
  }
}

resource waf 'Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies@2024-05-01' = {
  name: '${prefix}-gw-waf'
  location: location
  properties: {
    // Detection first: read the logs, then switch to Prevention (deploy.ps1 -Enforce).
    policySettings: { state: 'Enabled', mode: mode, requestBodyCheck: true }
    managedRules: { managedRuleSets: [ { ruleSetType: 'Microsoft_DefaultRuleSet', ruleSetVersion: '2.1' } ] }
  }
}

resource gw 'Microsoft.Network/applicationGateways@2024-05-01' = {
  name: gwName
  location: location
  properties: {
    sku: { name: 'WAF_v2', tier: 'WAF_v2' }
    autoscaleConfiguration: { minCapacity: 0, maxCapacity: 2 }
    firewallPolicy: { id: waf.id }
    sslPolicy: { policyType: 'Predefined', policyName: 'AppGwSslPolicy20220101' }
    gatewayIPConfigurations: [ { name: 'ip', properties: { subnet: { id: vnet.properties.subnets[0].id } } } ]
    sslCertificates: [ { name: 'lab', properties: { data: certPfxBase64, password: certPassword } } ]
    frontendIPConfigurations: [ { name: 'public', properties: { publicIPAddress: { id: pip.id } } } ]
    frontendPorts: [ { name: 'https', properties: { port: 443 } } ]
    backendAddressPools: [ { name: 'portal', properties: { backendAddresses: [ { fqdn: portal.outputs.hostName } ] } } ]
    probes: [
      { name: 'portal', properties: { protocol: 'Https', path: '/', interval: 30, timeout: 30, unhealthyThreshold: 3, pickHostNameFromBackendHttpSettings: true } }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'https'
        properties: { port: 443, protocol: 'Https', pickHostNameFromBackendAddress: true, requestTimeout: 30, probe: { id: '${gwId}/probes/portal' } }
      }
    ]
    httpListeners: [
      {
        name: 'https'
        properties: {
          frontendIPConfiguration: { id: '${gwId}/frontendIPConfigurations/public' }
          frontendPort: { id: '${gwId}/frontendPorts/https' }
          protocol: 'Https'
          sslCertificate: { id: '${gwId}/sslCertificates/lab' }
        }
      }
    ]
    rewriteRuleSets: [
      {
        name: 'headers'
        properties: {
          rewriteRules: [
            {
              name: 'safer-responses'
              ruleSequence: 100
              actionSet: {
                responseHeaderConfigurations: [
                  { headerName: 'Strict-Transport-Security', headerValue: 'max-age=31536000' }
                  { headerName: 'X-Content-Type-Options', headerValue: 'nosniff' }
                  { headerName: 'Server', headerValue: '' }
                ]
              }
            }
          ]
        }
      }
    ]
    requestRoutingRules: [
      {
        name: 'portal'
        properties: {
          ruleType: 'Basic'
          priority: 100
          httpListener: { id: '${gwId}/httpListeners/https' }
          backendAddressPool: { id: '${gwId}/backendAddressPools/portal' }
          backendHttpSettings: { id: '${gwId}/backendHttpSettingsCollection/https' }
          rewriteRuleSet: { id: '${gwId}/rewriteRuleSets/headers' }
        }
      }
    ]
  }
}

resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'waf-logs'
  scope: gw
  properties: { workspaceId: workspaceId, logs: [ { category: 'ApplicationGatewayFirewallLog', enabled: true } ] }
}

output portalUrl string = 'https://${pip.properties.dnsSettings.fqdn}'
output portalAppHost string = portal.outputs.hostName
