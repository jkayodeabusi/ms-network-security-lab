// T1·07 · The two networks. "plant" stands in for a factory that really lives on-prem.
param location string
param cloudPrefix string
param cloudGatewaySubnet string
param cloudDataSubnet string
param plantPrefix string
param plantGatewaySubnet string
param plantLineSubnet string

// NAT gateway for the plant: outbound only, so Azure Run Command and updates work. No VM has a public IP.
resource natIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-t107-plant-nat'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource nat 'Microsoft.Network/natGateways@2024-05-01' = {
  name: 'nat-t107-plant'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIpAddresses: [ { id: natIp.id } ] }
}

// Nothing from the internet, ever. The default rules already allow the other side of the tunnel.
resource nsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = {
  name: 'nsg-t107-line'
  location: location
  properties: {
    securityRules: [
      {
        name: 'deny-internet-inbound'
        properties: {
          priority: 4000
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourceAddressPrefix: 'Internet'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

resource cloud 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-t107-cloud'
  location: location
  properties: {
    addressSpace: { addressPrefixes: [ cloudPrefix ] }
    subnets: [
      { name: 'GatewaySubnet', properties: { addressPrefix: cloudGatewaySubnet } }
      { name: 'snet-data', properties: { addressPrefix: cloudDataSubnet, defaultOutboundAccess: false } }
    ]
  }
}

resource plant 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-t107-plant'
  location: location
  properties: {
    addressSpace: { addressPrefixes: [ plantPrefix ] }
    subnets: [
      { name: 'GatewaySubnet', properties: { addressPrefix: plantGatewaySubnet } }
      {
        name: 'snet-line'
        properties: {
          addressPrefix: plantLineSubnet
          defaultOutboundAccess: false
          natGateway: { id: nat.id }
          networkSecurityGroup: { id: nsg.id }
        }
      }
    ]
  }
}

output cloudVnetId string = cloud.id
output plantVnetId string = plant.id
output cloudGatewaySubnetId string = '${cloud.id}/subnets/GatewaySubnet'
output cloudDataSubnetId string = '${cloud.id}/subnets/snet-data'
output plantGatewaySubnetId string = '${plant.id}/subnets/GatewaySubnet'
output plantLineSubnetId string = '${plant.id}/subnets/snet-line'
