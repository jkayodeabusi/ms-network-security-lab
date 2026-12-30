// T1·06 · Building a Secure Azure Hub-and-Spoke Network with Virtual Network Manager and Azure Firewall
// COST: Azure Firewall Basic, NAT Gateway, DNS resolver and VPN gateway bill by the hour. They are OFF by default.
targetScope = 'resourceGroup'

param location string = resourceGroup().location
param prefix string = 't106'
param enableFirewall bool = false
param enableNat bool = false
param enableResolver bool = false
param enableVms bool = false
param enableFlowLogs bool = false
@description('A gateway that already exists in the hub. The lab does not create one (about 30 to 45 minutes and billed).')
param useHubGateway bool = false
@allowed([ 'Deny', 'Allow' ])
param adminPortAccess string = 'Deny'
param vmSize string = 'Standard_B2ats_v2'
param sshPublicKey string = ''

var firewallIp = '10.60.0.4'   // first usable address in AzureFirewallSubnet; verify.ps1 checks it
var apps = [
  { name: 'app01', prefix: '10.60.4.0/24' }
  { name: 'app02', prefix: '10.60.5.0/24' }
]

module hub 'modules/hub.bicep' = {
  name: 't106-hub'
  params: { location: location, prefix: prefix, enableNat: enableNat && enableFirewall }
}

module firewall 'modules/firewall.bicep' = if (enableFirewall) {
  name: 't106-firewall'
  params: { location: location, prefix: prefix, hubName: hub.outputs.name, spokeRange: '10.60.4.0/23' }
}

module spokes 'modules/spoke.bicep' = [for a in apps: {
  name: 't106-${a.name}'
  params: { location: location, prefix: prefix, app: a.name, addressPrefix: a.prefix, firewallIp: enableFirewall ? firewallIp : '' }
}]

module avnm 'modules/avnm.bicep' = {
  name: 't106-avnm'
  params: {
    location: location
    prefix: prefix
    hubId: hub.outputs.id
    spokeIds: [ spokes[0].outputs.id, spokes[1].outputs.id ]
    useHubGateway: useHubGateway
    adminPortAccess: adminPortAccess
  }
}

module vms 'modules/vm.bicep' = [for (a, i) in apps: if (enableVms) {
  name: 't106-vm-${a.name}'
  params: { location: location, prefix: prefix, app: a.name, subnetId: spokes[i].outputs.subnetId, vmSize: vmSize, sshPublicKey: sshPublicKey }
  dependsOn: [ firewall ]
}]

module dns 'modules/dns.bicep' = {
  name: 't106-dns'
  params: {
    location: location
    prefix: prefix
    hubId: hub.outputs.id
    linkedVnetIds: [ hub.outputs.id, spokes[0].outputs.id, spokes[1].outputs.id ]
    appIp: enableVms ? vms[0]!.outputs.privateIp : ''
    enableResolver: enableResolver
  }
}

resource logs 'Microsoft.Storage/storageAccounts@2023-05-01' = if (enableFlowLogs) {
  name: 'st${prefix}${uniqueString(resourceGroup().id)}'
  location: location
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: { minimumTlsVersion: 'TLS1_2', allowBlobPublicAccess: false }
}

module flow 'modules/flowlog.bicep' = if (enableFlowLogs) {
  name: 't106-flowlog'
  scope: resourceGroup('NetworkWatcherRG')
  params: { location: location, name: 'fl-${prefix}-app01', targetVnetId: spokes[0].outputs.id, storageId: logs.id }
}

output avnmName string = avnm.outputs.name
output connectivityId string = avnm.outputs.connectivityId
output securityId string = avnm.outputs.securityId
output natPublicIp string = hub.outputs.natPublicIp
output firewallIp string = enableFirewall ? firewall!.outputs.privateIp : ''
output resolverIp string = dns.outputs.resolverIp
