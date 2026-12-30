// Hub network: the shared subnets, plus NAT Gateway on the firewall subnet (never on a spoke).
param location string
param prefix string
param enableNat bool

resource natIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = if (enableNat) {
  name: 'pip-${prefix}-nat'
  location: location
  sku: { name: 'Standard' }
  zones: [ '1' ]
  properties: { publicIPAllocationMethod: 'Static' }
}

resource nat 'Microsoft.Network/natGateways@2024-05-01' = if (enableNat) {
  name: 'ng-${prefix}'
  location: location
  sku: { name: 'Standard' }
  zones: [ '1' ]
  properties: { publicIpAddresses: [ { id: natIp.id } ] }
}

resource hub 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${prefix}-hub'
  location: location
  properties: {
    addressSpace: { addressPrefixes: [ '10.60.0.0/22' ] }
    subnets: [
      {
        name: 'AzureFirewallSubnet'
        properties: union({ addressPrefix: '10.60.0.0/26' }, enableNat ? { natGateway: { id: nat.id } } : {})
      }
      { name: 'AzureFirewallManagementSubnet', properties: { addressPrefix: '10.60.0.64/26' } }
      { name: 'GatewaySubnet', properties: { addressPrefix: '10.60.0.128/27' } }
      { name: 'AzureBastionSubnet', properties: { addressPrefix: '10.60.0.192/26' } }
      { name: 'snet-private-endpoints', properties: { addressPrefix: '10.60.1.0/27', defaultOutboundAccess: false } }
      {
        name: 'snet-dns-inbound'
        properties: {
          addressPrefix: '10.60.1.32/28'
          delegations: [ { name: 'dns', properties: { serviceName: 'Microsoft.Network/dnsResolvers' } } ]
        }
      }
    ]
  }
}

output id string = hub.id
output name string = hub.name
output natPublicIp string = enableNat ? natIp!.properties.ipAddress : ''
