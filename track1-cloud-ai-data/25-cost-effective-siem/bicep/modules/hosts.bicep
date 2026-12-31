// Step 3 and 4 · The log forwarder (Linux) and, optionally, one Windows server. No inbound rule from the internet.
// Public IPs are only for the agent's outbound traffic; the NSG has no allow rule for inbound.
param location string
@secure()
param adminPassword string
param vmSize string
param enableWindows bool
param linuxDcrId string
param windowsDcrId string

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-t125'
  location: location
  properties: {}
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-t125'
  location: location
  properties: {
    addressSpace: { addressPrefixes: [ '10.125.0.0/24' ] }
    subnets: [ { name: 'logs', properties: { addressPrefix: '10.125.0.0/27', networkSecurityGroup: { id: nsg.id } } } ]
  }
}

var names = enableWindows ? [ 'linux', 'win' ] : [ 'linux' ]

resource pip 'Microsoft.Network/publicIPAddresses@2023-11-01' = [for n in names: {
  name: 'pip-t125-${n}'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}]

resource nic 'Microsoft.Network/networkInterfaces@2023-11-01' = [for (n, i) in names: {
  name: 'nic-t125-${n}'
  location: location
  properties: {
    ipConfigurations: [ {
      name: 'ip'
      properties: {
        subnet: { id: vnet.properties.subnets[0].id }
        publicIPAddress: { id: pip[i].id }
      }
    } ]
  }
}]

resource linux 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: 'vm-t125-fwd'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: vmSize }
    osProfile: { computerName: 'logfwd', adminUsername: 'labadmin', adminPassword: adminPassword }
    storageProfile: {
      imageReference: { publisher: 'Canonical', offer: 'ubuntu-24_04-lts', sku: 'server', version: 'latest' }
      osDisk: { createOption: 'FromImage', deleteOption: 'Delete', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    networkProfile: { networkInterfaces: [ { id: nic[0].id } ] }
  }
}

resource linuxAgent 'Microsoft.Compute/virtualMachines/extensions@2024-07-01' = {
  parent: linux
  name: 'AzureMonitorLinuxAgent'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Monitor'
    type: 'AzureMonitorLinuxAgent'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: true
  }
}

resource linuxRule 'Microsoft.Insights/dataCollectionRuleAssociations@2023-03-11' = {
  name: 'dcra-linux'
  scope: linux
  properties: { dataCollectionRuleId: linuxDcrId }
  dependsOn: [ linuxAgent ]
}

resource win 'Microsoft.Compute/virtualMachines@2024-07-01' = if (enableWindows) {
  name: 'vm-t125-win'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: vmSize }
    osProfile: { computerName: 'ward-srv01', adminUsername: 'labadmin', adminPassword: adminPassword }
    storageProfile: {
      imageReference: { publisher: 'MicrosoftWindowsServer', offer: 'WindowsServer', sku: '2022-datacenter-azure-edition-smalldisk', version: 'latest' }
      osDisk: { createOption: 'FromImage', deleteOption: 'Delete', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    networkProfile: { networkInterfaces: [ { id: nic[1].id } ] }
  }
}

resource winAgent 'Microsoft.Compute/virtualMachines/extensions@2024-07-01' = if (enableWindows) {
  parent: win
  name: 'AzureMonitorWindowsAgent'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Monitor'
    type: 'AzureMonitorWindowsAgent'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: true
  }
}

resource winRule 'Microsoft.Insights/dataCollectionRuleAssociations@2023-03-11' = if (enableWindows) {
  name: 'dcra-win'
  scope: win
  properties: { dataCollectionRuleId: windowsDcrId }
  dependsOn: [ winAgent ]
}

output linuxVm string = linux.name
output windowsVm string = enableWindows ? win.name : ''
