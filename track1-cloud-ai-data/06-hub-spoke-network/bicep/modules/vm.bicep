// A small Linux VM with no public IP. It listens on 22 (SSH) and on 3389 (standing in for RDP).
param location string
param prefix string
param app string
param subnetId string
param vmSize string
@description('A public key. Nobody signs in: the lab uses run-command.')
param sshPublicKey string

resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' = {
  name: 'nic-${prefix}-${app}'
  location: location
  properties: { ipConfigurations: [ { name: 'ip', properties: { subnet: { id: subnetId }, privateIPAllocationMethod: 'Dynamic' } } ] }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: 'vm-${prefix}-${app}'
  location: location
  properties: {
    hardwareProfile: { vmSize: vmSize }
    osProfile: {
      computerName: 'vm-${app}'
      adminUsername: 'labadmin'
      customData: base64('#cloud-config\nwrite_files:\n- path: /etc/systemd/system/fake-rdp.service\n  content: |\n    [Service]\n    ExecStart=/usr/bin/python3 -m http.server 3389 --directory /var/empty\n    Restart=always\n    [Install]\n    WantedBy=multi-user.target\nruncmd:\n- mkdir -p /var/empty\n- systemctl daemon-reload\n- systemctl enable --now fake-rdp\n')
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: { publicKeys: [ { path: '/home/labadmin/.ssh/authorized_keys', keyData: sshPublicKey } ] }
      }
    }
    storageProfile: {
      imageReference: { publisher: 'Canonical', offer: 'ubuntu-24_04-lts', sku: 'server', version: 'latest' }
      osDisk: { createOption: 'FromImage', deleteOption: 'Delete', managedDisk: { storageAccountType: 'Standard_LRS' } }
    }
    networkProfile: { networkInterfaces: [ { id: nic.id, properties: { deleteOption: 'Delete' } } ] }
  }
}

output privateIp string = nic.properties.ipConfigurations[0].properties.privateIPAddress
