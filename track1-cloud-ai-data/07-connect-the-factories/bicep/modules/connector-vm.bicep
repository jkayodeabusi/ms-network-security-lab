// T1·07 · Optional: the Windows server that runs the Entra private network connector. Only with EnablePrivateAccess.
// The password is random and thrown away: reset it in the portal when you need to sign in (guide Step 6).
param location string
param subnetId string
param vmSize string
@secure()
param adminPassword string

resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' = {
  name: 'nic-t107-conn'
  location: location
  properties: {
    ipConfigurations: [ { name: 'ipconfig1', properties: { subnet: { id: subnetId }, privateIPAllocationMethod: 'Dynamic' } } ]
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: 'vm-t107-conn'
  location: location
  properties: {
    hardwareProfile: { vmSize: vmSize }
    osProfile: { computerName: 'conn01', adminUsername: 'connadmin', adminPassword: adminPassword }
    storageProfile: {
      diskControllerType: 'NVMe'
      imageReference: { publisher: 'MicrosoftWindowsServer', offer: 'WindowsServer', sku: '2022-datacenter-azure-edition', version: 'latest' }
      osDisk: { createOption: 'FromImage', deleteOption: 'Delete', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    networkProfile: { networkInterfaces: [ { id: nic.id, properties: { deleteOption: 'Delete' } } ] }
  }
}
