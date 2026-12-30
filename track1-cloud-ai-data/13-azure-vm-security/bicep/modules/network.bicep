// Step 1 · No public address on the server, and nothing from the internet gets in.
param location string
param tags object

resource nsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = {
  name: 'nsg-t113-servers'
  location: location
  tags: tags
  properties: {} // Default rules only: inbound from the internet is denied.
}

// Outbound only, for the backup and attestation extensions. Billed by the hour.
resource natIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-t113-nat'
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource nat 'Microsoft.Network/natGateways@2024-05-01' = {
  name: 'ng-t113'
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: { publicIpAddresses: [{ id: natIp.id }] }
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-t113'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: ['10.13.0.0/16'] }
    subnets: [
      {
        name: 'snet-servers'
        properties: {
          addressPrefix: '10.13.1.0/24'
          networkSecurityGroup: { id: nsg.id }
          natGateway: { id: nat.id }
          defaultOutboundAccess: false
        }
      }
    ]
  }
}

// Step 2 · Azure Bastion Developer: free, shared, one session at a time. Not for production.
resource bastion 'Microsoft.Network/bastionHosts@2024-05-01' = {
  name: 'bas-t113'
  location: location
  tags: tags
  sku: { name: 'Developer' }
  properties: { virtualNetwork: { id: vnet.id } }
}

output subnetId string = vnet.properties.subnets[0].id
