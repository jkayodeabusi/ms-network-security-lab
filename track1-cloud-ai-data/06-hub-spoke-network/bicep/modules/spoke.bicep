// One application team's network. The NSG below is the team's mistake: it allows SSH and RDP from anywhere.
param location string
param prefix string
param app string
param addressPrefix string
param firewallIp string   // empty = no forced route

resource nsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = {
  name: 'nsg-${prefix}-${app}'
  location: location
  properties: {
    securityRules: [
      {
        name: 'team-allow-ssh-rdp-from-anywhere'
        properties: {
          priority: 100, direction: 'Inbound', access: 'Allow', protocol: 'Tcp'
          sourceAddressPrefix: '*', sourcePortRange: '*'
          destinationAddressPrefix: '*', destinationPortRanges: [ '22', '3389' ]
        }
      }
    ]
  }
}

// Every packet leaving the subnet goes to the hub firewall ("forced tunnelling" from the spoke).
resource routes 'Microsoft.Network/routeTables@2024-05-01' = if (!empty(firewallIp)) {
  name: 'rt-${prefix}-${app}'
  location: location
  properties: {
    disableBgpRoutePropagation: true
    routes: [
      { name: 'all-to-firewall', properties: { addressPrefix: '0.0.0.0/0', nextHopType: 'VirtualAppliance', nextHopIpAddress: firewallIp } }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${prefix}-${app}'
  location: location
  properties: {
    addressSpace: { addressPrefixes: [ addressPrefix ] }
    subnets: [
      {
        name: 'snet-workload'
        properties: union({
          addressPrefix: cidrSubnet(addressPrefix, 26, 0)
          defaultOutboundAccess: false   // private subnet: no hidden public IP
          networkSecurityGroup: { id: nsg.id }
        }, empty(firewallIp) ? {} : { routeTable: { id: routes.id } })
      }
    ]
  }
}

output id string = vnet.id
output name string = vnet.name
output subnetId string = vnet.properties.subnets[0].id
