// T1·07 · The site-to-site connections, both ends.
// resilient = true : BGP, and the plant builds a tunnel to BOTH cloud instances.
// resilient = false: the break-it. One tunnel, static routes.
param location string
param resilient bool
param cloudGatewayName string
param plantGatewayName string
param cloudPrefix string
param plantPrefix string
@secure()
param sharedKey string

resource cloudGw 'Microsoft.Network/virtualNetworkGateways@2024-05-01' existing = { name: cloudGatewayName }
resource plantGw 'Microsoft.Network/virtualNetworkGateways@2024-05-01' existing = { name: plantGatewayName }
resource cloudIp0 'Microsoft.Network/publicIPAddresses@2024-05-01' existing = { name: 'pip-${cloudGatewayName}-0' }
resource cloudIp1 'Microsoft.Network/publicIPAddresses@2024-05-01' existing = { name: 'pip-${cloudGatewayName}-1' }
resource plantIp 'Microsoft.Network/publicIPAddresses@2024-05-01' existing = { name: 'pip-${plantGatewayName}-0' }

// Custom IPsec/IKE policy. Both ends must say exactly the same, or the tunnel never comes up.
var ipsecPolicy = {
  ikeEncryption: 'GCMAES256'
  ikeIntegrity: 'SHA384'
  dhGroup: 'ECP384'
  ipsecEncryption: 'GCMAES256'
  ipsecIntegrity: 'GCMAES256'
  pfsGroup: 'ECP384'
  saLifeTimeSeconds: 27000
  saDataSizeKilobytes: 102400000
}

// ── Cloud side: what the plant looks like ──
resource lngPlant 'Microsoft.Network/localNetworkGateways@2024-05-01' = {
  name: 'lng-t107-plant'
  location: location
  properties: {
    gatewayIpAddress: plantIp.properties.ipAddress
    localNetworkAddressSpace: { addressPrefixes: resilient ? [] : [ plantPrefix ] }
    bgpSettings: resilient ? {
      asn: plantGw.properties.bgpSettings.asn
      bgpPeeringAddress: plantGw.properties.bgpSettings.bgpPeeringAddresses[0].defaultBgpIpAddresses[0]
    } : null
  }
}

resource toPlant 'Microsoft.Network/connections@2024-05-01' = {
  name: 'cn-t107-cloud-to-plant'
  location: location
  properties: {
    connectionType: 'IPsec'
    connectionProtocol: 'IKEv2'
    virtualNetworkGateway1: { id: cloudGw.id, properties: {} }
    localNetworkGateway2: { id: lngPlant.id, properties: {} }
    sharedKey: sharedKey
    enableBgp: resilient
    ipsecPolicies: [ ipsecPolicy ]
  }
}

// ── Plant side: one entry per cloud instance. The second one is what survives maintenance. ──
var instances = resilient ? 2 : 1

resource lngCloud 'Microsoft.Network/localNetworkGateways@2024-05-01' = [for i in range(0, instances): {
  name: 'lng-t107-cloud${i}'
  location: location
  properties: {
    gatewayIpAddress: i == 0 ? cloudIp0.properties.ipAddress : cloudIp1.properties.ipAddress
    localNetworkAddressSpace: { addressPrefixes: resilient ? [] : [ cloudPrefix ] }
    bgpSettings: resilient ? {
      asn: cloudGw.properties.bgpSettings.asn
      bgpPeeringAddress: cloudGw.properties.bgpSettings.bgpPeeringAddresses[i].defaultBgpIpAddresses[0]
    } : null
  }
}]

resource toCloud 'Microsoft.Network/connections@2024-05-01' = [for i in range(0, instances): {
  name: 'cn-t107-plant-to-cloud${i}'
  location: location
  properties: {
    connectionType: 'IPsec'
    connectionProtocol: 'IKEv2'
    virtualNetworkGateway1: { id: plantGw.id, properties: {} }
    localNetworkGateway2: { id: lngCloud[i].id, properties: {} }
    sharedKey: sharedKey
    enableBgp: resilient
    ipsecPolicies: [ ipsecPolicy ]
  }
}]
