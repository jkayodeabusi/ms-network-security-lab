// T1·07 · Connecting Factories to Azure with VPN, ExpressRoute and Entra Private Access.
// COST: about $0.56 an hour while deployed (two VpnGw1AZ gateways, NAT gateway, public IPs, one small VM).
//       The connector VM (EnablePrivateAccess) adds more. Run teardown.ps1 the same day.
// ExpressRoute is not built: it needs a circuit from a connectivity provider.
targetScope = 'resourceGroup'

param location string = resourceGroup().location
param resilient bool = true
param enableConnectorVm bool = false
param vmSize string = 'Standard_F1als_v7'
param connectorVmSize string = 'Standard_D2als_v6'
param storageName string = 'stt107${uniqueString(resourceGroup().id)}'
param sshPublicKey string

@secure()
param sharedKey string
@secure()
param connectorPassword string = ''

param cloudPrefix string = '10.70.0.0/16'
param plantPrefix string = '10.17.0.0/16'

module network 'modules/network.bicep' = {
  name: 'network'
  params: {
    location: location
    cloudPrefix: cloudPrefix
    cloudGatewaySubnet: cidrSubnet(cloudPrefix, 24, 255)
    cloudDataSubnet: cidrSubnet(cloudPrefix, 24, 1)
    plantPrefix: plantPrefix
    plantGatewaySubnet: cidrSubnet(plantPrefix, 24, 255)
    plantLineSubnet: cidrSubnet(plantPrefix, 24, 1)
  }
}

module cloudGw 'modules/vpn-gateway.bicep' = {
  name: 'cloud-gateway'
  params: { location: location, name: 'vgw-t107-cloud', gatewaySubnetId: network.outputs.cloudGatewaySubnetId, asn: 65010, activeActive: true }
}

// The "plant's VPN device": one instance, like one box on a factory wall.
module plantGw 'modules/vpn-gateway.bicep' = {
  name: 'plant-gateway'
  params: { location: location, name: 'vgw-t107-plant', gatewaySubnetId: network.outputs.plantGatewaySubnetId, asn: 65020, activeActive: false }
}

module tunnels 'modules/tunnels.bicep' = {
  name: 'tunnels'
  params: {
    location: location
    resilient: resilient
    cloudGatewayName: cloudGw.outputs.name
    plantGatewayName: plantGw.outputs.name
    cloudPrefix: cloudPrefix
    plantPrefix: plantPrefix
    sharedKey: sharedKey
  }
}

module storage 'modules/storage.bicep' = {
  name: 'storage'
  params: {
    location: location
    storageName: storageName
    dataSubnetId: network.outputs.cloudDataSubnetId
    cloudVnetId: network.outputs.cloudVnetId
    plantVnetId: network.outputs.plantVnetId
  }
}

module line 'modules/line-vm.bicep' = {
  name: 'line-vm'
  params: {
    location: location
    subnetId: network.outputs.plantLineSubnetId
    storageName: storage.outputs.storageName
    sshPublicKey: sshPublicKey
    vmSize: vmSize
  }
}

module connector 'modules/connector-vm.bicep' = if (enableConnectorVm) {
  name: 'connector-vm'
  params: { location: location, subnetId: network.outputs.plantLineSubnetId, vmSize: connectorVmSize, adminPassword: connectorPassword }
}

output storageName string = storage.outputs.storageName
output lineVmIp string = line.outputs.privateIp
