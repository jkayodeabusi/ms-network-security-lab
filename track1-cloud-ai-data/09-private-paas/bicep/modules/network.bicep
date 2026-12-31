// The company's network, plus the NAT gateway that lets run-command results leave the probe subnet.
param location string

@description('Storage accounts the probe subnet may reach over its service endpoint. Everything else is refused.')
param allowedStorageIds string[]

resource natIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-nat-t109'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource nat 'Microsoft.Network/natGateways@2023-11-01' = {
  name: 'nat-t109'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIpAddresses: [{ id: natIp.id }] }
}

// Step 4 · Service endpoint policy: storage traffic from this subnet may reach OUR account only.
resource sep 'Microsoft.Network/serviceEndpointPolicies@2023-11-01' = {
  name: 'sep-t109-own-storage'
  location: location
  properties: {
    serviceEndpointPolicyDefinitions: [
      {
        name: 'own-accounts-only'
        properties: {
          service: 'Microsoft.Storage'
          serviceResources: allowedStorageIds
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-t109-company'
  location: location
  properties: {
    addressSpace: { addressPrefixes: ['10.20.0.0/16'] }
    subnets: [
      {
        name: 'snet-probe'
        properties: {
          addressPrefix: '10.20.1.0/24'
          defaultOutboundAccess: false
          natGateway: { id: nat.id }
          serviceEndpoints: [{ service: 'Microsoft.Storage' }]
          serviceEndpointPolicies: [{ id: sep.id }]
        }
      }
      {
        name: 'snet-endpoints'
        properties: { addressPrefix: '10.20.2.0/24', defaultOutboundAccess: false }
      }
      {
        name: 'snet-api'
        properties: { addressPrefix: '10.20.3.0/24', defaultOutboundAccess: false }
      }
      {
        // Step 5 · The Private Link service takes its NAT addresses from here.
        name: 'snet-pls'
        properties: {
          addressPrefix: '10.20.4.0/24'
          defaultOutboundAccess: false
          privateLinkServiceNetworkPolicies: 'Disabled'
        }
      }
      {
        // Step 8 (optional) · DNS Private Resolver inbound endpoint.
        name: 'snet-resolver'
        properties: {
          addressPrefix: '10.20.5.0/28'
          defaultOutboundAccess: false
          delegations: [{ name: 'resolver', properties: { serviceName: 'Microsoft.Network/dnsResolvers' } }]
        }
      }
    ]
  }
}

output vnetId string = vnet.id
output vnetName string = vnet.name
output probeSubnetId string = vnet.properties.subnets[0].id
output endpointSubnetId string = vnet.properties.subnets[1].id
output apiSubnetId string = vnet.properties.subnets[2].id
output plsSubnetId string = vnet.properties.subnets[3].id
output resolverSubnetId string = vnet.properties.subnets[4].id
