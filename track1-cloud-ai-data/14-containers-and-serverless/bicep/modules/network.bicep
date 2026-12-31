// One network: AKS nodes, the registry's private endpoint, and the Container Apps environment.
param prefix string
param location string

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${prefix}'
  location: location
  properties: {
    addressSpace: { addressPrefixes: ['10.14.0.0/16'] }
    subnets: [
      { name: 'snet-aks', properties: { addressPrefix: '10.14.0.0/22' } }
      { name: 'snet-pe', properties: { addressPrefix: '10.14.4.0/27' } }
      {
        name: 'snet-apps'
        properties: {
          addressPrefix: '10.14.5.0/27'
          delegations: [{ name: 'apps', properties: { serviceName: 'Microsoft.App/environments' } }]
        }
      }
    ]
  }
}

output vnetId string = vnet.id
output aksSubnetId string = vnet.properties.subnets[0].id
output peSubnetId string = vnet.properties.subnets[1].id
output appsSubnetId string = vnet.properties.subnets[2].id
