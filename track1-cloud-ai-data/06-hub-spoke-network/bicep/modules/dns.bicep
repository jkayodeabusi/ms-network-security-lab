// A private DNS zone for internal names. The Private Resolver (inbound) is what on-premises DNS forwards to.
param location string
param prefix string
param hubId string
param linkedVnetIds array
param appIp string
param enableResolver bool

resource zone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: 'brackmoor.internal'
  location: 'global'
}

resource links 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = [for (id, i) in linkedVnetIds: {
  parent: zone
  name: 'link-${i}'
  location: 'global'
  properties: { registrationEnabled: false, virtualNetwork: { id: id } }
}]

resource record 'Microsoft.Network/privateDnsZones/A@2024-06-01' = if (!empty(appIp)) {
  parent: zone
  name: 'orders'
  properties: { ttl: 300, aRecords: [ { ipv4Address: appIp } ] }
}

resource resolver 'Microsoft.Network/dnsResolvers@2022-07-01' = if (enableResolver) {
  name: 'dnspr-${prefix}'
  location: location
  properties: { virtualNetwork: { id: hubId } }
}

resource inbound 'Microsoft.Network/dnsResolvers/inboundEndpoints@2022-07-01' = if (enableResolver) {
  parent: resolver
  name: 'in'
  location: location
  properties: { ipConfigurations: [ { subnet: { id: '${hubId}/subnets/snet-dns-inbound' }, privateIpAllocationMethod: 'Dynamic' } ] }
}

output resolverIp string = enableResolver ? inbound!.properties.ipConfigurations[0].privateIpAddress : ''
