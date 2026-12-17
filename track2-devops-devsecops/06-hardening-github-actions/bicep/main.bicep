// T2·06 · Step 9 · Azure private networking for GitHub-hosted runners (facts P19-P22).
// OFF by default: enable_private_networking = false deploys NOTHING. Turning it on needs GitHub Team or Enterprise
// Cloud and larger runners (billed per minute), and an Azure subscription (the VNet and NSG themselves are free).
// After deploy: copy the output githubId into GitHub > org Settings > Hosted compute networking > New network
// configuration, then attach it to a runner group with a larger runner (guide G9).
targetScope = 'resourceGroup'

@description('Deploy the private-networking resources. Default false: nothing is created.')
param enable_private_networking bool = false

@description('Azure region. Must be one GitHub supports for private networking (facts P19), e.g. eastus, westeurope.')
param location string = resourceGroup().location

@description('Your GitHub organization databaseId (GraphQL: query { organization(login: "<org>") { databaseId } }).')
param github_business_id string = ''

param prefix string = 't206'
param vnet_cidr string = '10.62.0.0/16'
param runner_subnet_cidr string = '10.62.1.0/24'

// NSG: outbound HTTPS to the internet (GitHub services), plus Azure Storage (Actions cache and logs), everything else
// outbound denied. GitHub's IP-list NSG template is retired after 2026-07-01 (P22): for domain-level control put
// Azure Firewall FQDN rules in front, using the domains from https://api.github.com/meta.
resource nsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = if (enable_private_networking) {
  name: '${prefix}-runner-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowVnetOutbound'
        properties: { priority: 200, direction: 'Outbound', access: 'Allow', protocol: '*', sourceAddressPrefix: '*', sourcePortRange: '*', destinationAddressPrefix: 'VirtualNetwork', destinationPortRange: '*' }
      }
      {
        name: 'AllowStorageOutbound'
        properties: { priority: 210, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', sourceAddressPrefix: '*', sourcePortRange: '*', destinationAddressPrefix: 'Storage', destinationPortRange: '443' }
      }
      {
        name: 'AllowHttpsOutbound'
        properties: { priority: 220, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', sourceAddressPrefix: '*', sourcePortRange: '*', destinationAddressPrefix: 'Internet', destinationPortRange: '443' }
      }
      {
        name: 'DenyAllOtherOutbound'
        properties: { priority: 4000, direction: 'Outbound', access: 'Deny', protocol: '*', sourceAddressPrefix: '*', sourcePortRange: '*', destinationAddressPrefix: '*', destinationPortRange: '*' }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = if (enable_private_networking) {
  name: '${prefix}-runner-vnet'
  location: location
  properties: {
    addressSpace: { addressPrefixes: [ vnet_cidr ] }
    subnets: [
      {
        name: 'github-runners'
        properties: {
          addressPrefix: runner_subnet_cidr
          networkSecurityGroup: { id: nsg.id }
          // The subnet is delegated to GitHub: the runner's NIC is placed here for each job (P21).
          delegations: [
            { name: 'github-network-settings', properties: { serviceName: 'GitHub.Network/networkSettings' } }
          ]
        }
      }
    ]
  }
}

// GitHub.Network/networkSettings: the link between your org and the subnet (P21). Register the provider first:
//   az provider register --namespace GitHub.Network
resource networkSettings 'GitHub.Network/networkSettings@2024-04-02' = if (enable_private_networking) {
  name: '${prefix}-github-network-settings'
  location: location
  properties: {
    businessId: github_business_id
    subnetId: vnet!.properties.subnets[0].id
  }
}

@description('Paste this into GitHub > Hosted compute networking (the network settings resource ID GitHub asks for).')
output githubId string = enable_private_networking ? networkSettings!.tags.GitHubId : 'not deployed (enable_private_networking = false)'
