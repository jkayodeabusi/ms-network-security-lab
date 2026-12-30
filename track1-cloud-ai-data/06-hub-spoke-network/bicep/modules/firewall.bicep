// Azure Firewall Basic. Basic always needs the management subnet and its own public IP.
param location string
param prefix string
param hubName string
param spokeRange string

resource hub 'Microsoft.Network/virtualNetworks@2024-05-01' existing = { name: hubName }

resource ips 'Microsoft.Network/publicIPAddresses@2024-05-01' = [for n in [ 'fw', 'fwmgmt' ]: {
  name: 'pip-${prefix}-${n}'
  location: location
  sku: { name: 'Standard' }
  zones: [ '1' ]   // a zonal firewall only accepts public IPs in the same zone
  properties: { publicIPAllocationMethod: 'Static' }
}]

resource policy 'Microsoft.Network/firewallPolicies@2024-05-01' = {
  name: 'afwp-${prefix}'
  location: location
  properties: { sku: { tier: 'Basic' }, threatIntelMode: 'Alert' }
}

// The firewall allows admin ports between spokes on purpose (a flat migration rule, as many estates have).
// What stops RDP and SSH is the security admin rule, so removing it is visible.
resource rules 'Microsoft.Network/firewallPolicies/ruleCollectionGroups@2024-05-01' = {
  parent: policy
  name: 'rcg-lab'
  properties: {
    priority: 200
    ruleCollections: [
      {
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        name: 'spoke-to-spoke'
        priority: 100
        action: { type: 'Allow' }
        rules: [
          { ruleType: 'NetworkRule', name: 'admin-ports', ipProtocols: [ 'TCP' ], sourceAddresses: [ spokeRange ], destinationAddresses: [ spokeRange ], destinationPorts: [ '22', '3389' ] }
        ]
      }
      {
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        name: 'egress'
        priority: 200
        action: { type: 'Allow' }
        rules: [
          { ruleType: 'ApplicationRule', name: 'show-my-ip', protocols: [ { protocolType: 'Https', port: 443 } ], sourceAddresses: [ spokeRange ], targetFqdns: [ 'api.ipify.org' ] }
        ]
      }
    ]
  }
}

resource firewall 'Microsoft.Network/azureFirewalls@2024-05-01' = {
  name: 'afw-${prefix}'
  location: location
  zones: [ '1' ]   // zonal, to match the Standard NAT Gateway
  properties: {
    sku: { name: 'AZFW_VNet', tier: 'Basic' }
    firewallPolicy: { id: policy.id }
    ipConfigurations: [
      { name: 'data', properties: { subnet: { id: '${hub.id}/subnets/AzureFirewallSubnet' }, publicIPAddress: { id: ips[0].id } } }
    ]
    managementIpConfiguration: {
      name: 'mgmt'
      properties: { subnet: { id: '${hub.id}/subnets/AzureFirewallManagementSubnet' }, publicIPAddress: { id: ips[1].id } }
    }
  }
  dependsOn: [ rules ]
}

output privateIp string = firewall.properties.ipConfigurations[0].properties.privateIPAddress
