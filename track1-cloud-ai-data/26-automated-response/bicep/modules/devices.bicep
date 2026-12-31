// Step 4 · Three small stand-ins: a ward PC, an MRI workstation and the image server (PACS).
// Ward and MRI send the image server a request every 10 seconds, so "is it cut off?" has a real answer.
param location string
param vmSize string
@secure()
param adminPassword string

var pacsIp = '10.126.1.10'
var server = '''#cloud-config
runcmd:
  - systemd-run --unit=pacs --property=Restart=always python3 -u -m http.server 8080 --directory /srv
'''
var client = '''#cloud-config
runcmd:
  - systemd-run --unit=images --property=Restart=always bash -c 'while true; do curl -s -m 3 -o /dev/null "http://10.126.1.10:8080/?from=$(hostname)"; sleep 10; done'
'''
var devices = [
  { name: 'vm-t126-pacs', ip: pacsIp, data: server }
  { name: 'vm-t126-ward', ip: '10.126.1.11', data: client }
  { name: 'vm-t126-mri', ip: '10.126.1.12', data: client }
]

// Each device has its own rule list, so cutting one off never touches another.
resource nsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = [for d in devices: {
  name: 'nsg-${d.name}'
  location: location
}]

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-t126'
  location: location
  properties: {
    addressSpace: { addressPrefixes: [ '10.126.0.0/16' ] }
    subnets: [ { name: 'ward', properties: { addressPrefix: '10.126.1.0/24' } } ]
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' = [for (d, i) in devices: {
  name: 'nic-${d.name}'
  location: location
  properties: {
    networkSecurityGroup: { id: nsg[i].id }
    ipConfigurations: [ {
      name: 'ip'
      properties: {
        subnet: { id: vnet.properties.subnets[0].id }
        privateIPAllocationMethod: 'Static'
        privateIPAddress: d.ip
      }
    } ]
  }
}]

resource vm 'Microsoft.Compute/virtualMachines@2024-07-01' = [for (d, i) in devices: {
  name: d.name
  location: location
  properties: {
    hardwareProfile: { vmSize: vmSize }
    osProfile: {
      computerName: d.name
      adminUsername: 'labadmin'
      adminPassword: adminPassword
      customData: base64(d.data)
    }
    storageProfile: {
      imageReference: { publisher: 'Canonical', offer: 'ubuntu-24_04-lts', sku: 'server', version: 'latest' }
      osDisk: { createOption: 'FromImage', deleteOption: 'Delete', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    networkProfile: { networkInterfaces: [ { id: nic[i].id, properties: { deleteOption: 'Delete' } } ] }
  }
}]

// The image server is deliberately not in this list: the playbook can never cut it off.
output isolatableNsgNames array = [ 'nsg-vm-t126-ward', 'nsg-vm-t126-mri' ]
