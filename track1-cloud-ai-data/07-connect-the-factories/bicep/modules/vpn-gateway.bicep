// T1·07 · One route-based VPN gateway with BGP. Active-active = two instances, two public IPs, two tunnels.
// COST: bills by the hour from the moment it exists, used or not.
param location string
param name string
param gatewaySubnetId string
param asn int
param activeActive bool

var ipCount = activeActive ? 2 : 1

resource ips 'Microsoft.Network/publicIPAddresses@2024-05-01' = [for i in range(0, ipCount): {
  name: 'pip-${name}-${i}'
  location: location
  sku: { name: 'Standard' }
  zones: [ '1', '2', '3' ]
  properties: { publicIPAllocationMethod: 'Static' }
}]

resource gateway 'Microsoft.Network/virtualNetworkGateways@2024-05-01' = {
  name: name
  location: location
  properties: {
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    vpnGatewayGeneration: 'Generation1'
    sku: { name: 'VpnGw1AZ', tier: 'VpnGw1AZ' }
    activeActive: activeActive
    enableBgp: true
    bgpSettings: { asn: asn }
    ipConfigurations: [for i in range(0, ipCount): {
      name: 'ipconfig${i}'
      properties: {
        privateIPAllocationMethod: 'Dynamic'
        subnet: { id: gatewaySubnetId }
        publicIPAddress: { id: ips[i].id }
      }
    }]
  }
}

output name string = gateway.name
