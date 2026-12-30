// Azure Virtual Network Manager: builds the peerings, and writes the org-wide "no" that an NSG cannot undo.
// Nothing here takes effect until it is committed (scripts/common.ps1, Publish-AvnmConfig).
param location string
param prefix string
param hubId string
param spokeIds array
param useHubGateway bool
@description('THE BREAK-IT LINE: Deny blocks the ports. Allow hands the decision back to the team\'s NSG.')
@allowed([ 'Deny', 'Allow' ])
param adminPortAccess string = 'Deny'

resource avnm 'Microsoft.Network/networkManagers@2024-05-01' = {
  name: 'vnm-${prefix}'
  location: location
  properties: {
    networkManagerScopes: { subscriptions: [ subscription().id ] }
    networkManagerScopeAccesses: [ 'Connectivity', 'SecurityAdmin' ]
  }
}

resource spokes 'Microsoft.Network/networkManagers/networkGroups@2024-05-01' = {
  parent: avnm
  name: 'ng-spokes'
  properties: { description: 'Application team networks' }
}

// Static members keep the lab predictable. At 30 teams use dynamic membership (Azure Policy): guide step 2.
resource members 'Microsoft.Network/networkManagers/networkGroups/staticMembers@2024-05-01' = [for (id, i) in spokeIds: {
  parent: spokes
  name: 'spoke-${i}'
  properties: { resourceId: id }
}]

resource topology 'Microsoft.Network/networkManagers/connectivityConfigurations@2024-05-01' = {
  parent: avnm
  name: 'cc-hub-spoke'
  properties: {
    connectivityTopology: 'HubAndSpoke'
    hubs: [ { resourceId: hubId, resourceType: 'Microsoft.Network/virtualNetworks' } ]
    appliesToGroups: [
      { networkGroupId: spokes.id, groupConnectivity: 'None', useHubGateway: useHubGateway ? 'True' : 'False', isGlobal: 'False' }
    ]
    deleteExistingPeering: 'False'
    isGlobal: 'False'
  }
}

resource security 'Microsoft.Network/networkManagers/securityAdminConfigurations@2024-05-01' = {
  parent: avnm
  name: 'sac-org'
  properties: {}
}

resource collection 'Microsoft.Network/networkManagers/securityAdminConfigurations/ruleCollections@2024-05-01' = {
  parent: security
  name: 'rc-admin-ports'
  properties: { appliesToGroups: [ { networkGroupId: spokes.id } ] }
}

// Bastion keeps working: "Allow" lets the NSG still decide, and it wins over the deny by priority.
resource bastion 'Microsoft.Network/networkManagers/securityAdminConfigurations/ruleCollections/rules@2024-05-01' = {
  parent: collection
  name: 'allow-bastion'
  kind: 'Custom'
  properties: {
    priority: 90, direction: 'Inbound', access: 'Allow', protocol: 'Tcp'
    sources: [ { addressPrefixType: 'IPPrefix', addressPrefix: '10.60.0.192/26' } ]
    destinations: [ { addressPrefixType: 'IPPrefix', addressPrefix: '*' } ]
    sourcePortRanges: [ '0-65535' ]
    destinationPortRanges: [ '22', '3389' ]
  }
}

resource deny 'Microsoft.Network/networkManagers/securityAdminConfigurations/ruleCollections/rules@2024-05-01' = {
  parent: collection
  name: 'deny-ssh-rdp'
  kind: 'Custom'
  properties: {
    priority: 100, direction: 'Inbound', access: adminPortAccess, protocol: 'Tcp'
    sources: [ { addressPrefixType: 'IPPrefix', addressPrefix: '*' } ]
    destinations: [ { addressPrefixType: 'IPPrefix', addressPrefix: '*' } ]
    sourcePortRanges: [ '0-65535' ]
    destinationPortRanges: [ '22', '3389' ]
  }
}

output name string = avnm.name
output connectivityId string = topology.id
output securityId string = security.id
