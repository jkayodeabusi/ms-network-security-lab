// T1·07 · The inspection line: one small VM in the plant that uploads a "camera image" every 10 seconds.
param location string
param subnetId string
param storageName string
param sshPublicKey string
param vmSize string

var script = loadTextContent('../../scripts/uploader.sh')
var cloudInit = '''
#cloud-config
write_files:
  - path: /opt/line/uploader.sh
    permissions: '0755'
    encoding: b64
    content: __SCRIPT__
  - path: /opt/line/www/index.html
    content: Plant line dashboard (made-up data)
  - path: /etc/systemd/system/line-uploader.service
    content: |
      [Service]
      ExecStart=/opt/line/uploader.sh __ACCOUNT__
      Restart=always
      [Install]
      WantedBy=multi-user.target
  - path: /etc/systemd/system/line-dashboard.service
    content: |
      [Service]
      ExecStart=/usr/bin/python3 -m http.server 8080 --directory /opt/line/www
      Restart=always
      [Install]
      WantedBy=multi-user.target
runcmd:
  - systemctl daemon-reload
  - systemctl enable --now line-uploader line-dashboard
'''

resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' = {
  name: 'nic-t107-line'
  location: location
  properties: {
    ipConfigurations: [ { name: 'ipconfig1', properties: { subnet: { id: subnetId }, privateIPAllocationMethod: 'Dynamic' } } ]
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: 'vm-t107-line'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: vmSize }
    osProfile: {
      computerName: 'line01'
      adminUsername: 'lineadmin'
      customData: base64(replace(replace(cloudInit, '__SCRIPT__', base64(replace(script, '\r', ''))), '__ACCOUNT__', storageName))
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: { publicKeys: [ { path: '/home/lineadmin/.ssh/authorized_keys', keyData: sshPublicKey } ] }
      }
    }
    storageProfile: {
      diskControllerType: 'NVMe'
      imageReference: { publisher: 'Canonical', offer: 'ubuntu-24_04-lts', sku: 'server', version: 'latest' }
      osDisk: { createOption: 'FromImage', deleteOption: 'Delete', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    networkProfile: { networkInterfaces: [ { id: nic.id, properties: { deleteOption: 'Delete' } } ] }
  }
}

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageName }

// Storage Blob Data Contributor, on this one account.
var blobContributor = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
resource canUpload 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, vm.id, blobContributor)
  scope: storage
  properties: {
    principalId: vm.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobContributor)
  }
}

output privateIp string = nic.properties.ipConfigurations[0].properties.privateIPAddress
