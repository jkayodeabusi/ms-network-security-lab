// Step 5 · The scoring API behind a Standard load balancer, offered to hospitals as a Private Link service,
// and one hospital network that connects to it. The hospital uses the SAME address range as the company on purpose.
param location string
param apiSubnetId string
param plsSubnetId string
param sshPublicKey string
param vmSize string

var server = '''#cloud-config
write_files:
  - path: /opt/score/server.py
    content: |
      from http.server import BaseHTTPRequestHandler, HTTPServer
      class H(BaseHTTPRequestHandler):
          def do_GET(self):
              body = ('{"service":"scoring-api","score":0.42,"seen_source":"%s"}' % self.client_address[0]).encode()
              self.send_response(200); self.send_header('Content-Type', 'application/json'); self.end_headers()
              self.wfile.write(body)
      HTTPServer(('0.0.0.0', 8080), H).serve_forever()
  - path: /etc/systemd/system/score.service
    content: |
      [Unit]
      Description=Made-up scoring API
      [Service]
      ExecStart=/usr/bin/python3 /opt/score/server.py
      Restart=always
      DynamicUser=yes
      [Install]
      WantedBy=multi-user.target
runcmd:
  - systemctl daemon-reload
  - systemctl enable --now score
'''

resource lb 'Microsoft.Network/loadBalancers@2023-11-01' = {
  name: 'lbi-t109-score'
  location: location
  sku: { name: 'Standard' }
  properties: {
    frontendIPConfigurations: [{ name: 'fe', properties: { subnet: { id: apiSubnetId }, privateIPAllocationMethod: 'Dynamic' } }]
    backendAddressPools: [{ name: 'be' }]
    probes: [{ name: 'http', properties: { protocol: 'Tcp', port: 8080 } }]
    loadBalancingRules: [
      {
        name: 'score'
        properties: {
          protocol: 'Tcp'
          frontendPort: 80
          backendPort: 8080
          frontendIPConfiguration: { id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', 'lbi-t109-score', 'fe') }
          backendAddressPool: { id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', 'lbi-t109-score', 'be') }
          probe: { id: resourceId('Microsoft.Network/loadBalancers/probes', 'lbi-t109-score', 'http') }
        }
      }
    ]
  }
}

resource apiNic 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-vm-t109-api'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ip1'
        properties: {
          subnet: { id: apiSubnetId }
          privateIPAllocationMethod: 'Dynamic'
          loadBalancerBackendAddressPools: [{ id: lb.properties.backendAddressPools[0].id }]
        }
      }
    ]
  }
}

resource apiVm 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: 'vm-t109-api'
  location: location
  properties: {
    hardwareProfile: { vmSize: vmSize }
    storageProfile: {
      imageReference: { publisher: 'Canonical', offer: 'ubuntu-24_04-lts', sku: 'server', version: 'latest' }
      osDisk: { createOption: 'FromImage', deleteOption: 'Delete', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    osProfile: {
      computerName: 'vm-t109-api'
      adminUsername: 'labadmin'
      customData: base64(server)
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: { publicKeys: [{ path: '/home/labadmin/.ssh/authorized_keys', keyData: sshPublicKey }] }
      }
    }
    networkProfile: { networkInterfaces: [{ id: apiNic.id, properties: { deleteOption: 'Delete' } }] }
  }
}

resource pls 'Microsoft.Network/privateLinkServices@2023-11-01' = {
  name: 'pls-t109-score'
  location: location
  properties: {
    loadBalancerFrontendIpConfigurations: [{ id: lb.properties.frontendIPConfigurations[0].id }]
    ipConfigurations: [{ name: 'nat1', properties: { subnet: { id: plsSubnetId }, privateIPAllocationMethod: 'Dynamic' } }]
    visibility: { subscriptions: [subscription().subscriptionId] }
    // No auto-approval: a person says yes to each hospital (scripts/approve-hospital.ps1).
    autoApproval: { subscriptions: [] }
  }
}

// ── The hospital ─────────────────────────────────────────────────────────────
resource hospitalIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-nat-t109-hospital'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource hospitalNat 'Microsoft.Network/natGateways@2023-11-01' = {
  name: 'nat-t109-hospital'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIpAddresses: [{ id: hospitalIp.id }] }
}

resource hospital 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-t109-hospital'
  location: location
  properties: {
    addressSpace: { addressPrefixes: ['10.20.0.0/16'] }
    subnets: [
      { name: 'snet-app', properties: { addressPrefix: '10.20.1.0/24', defaultOutboundAccess: false, natGateway: { id: hospitalNat.id } } }
    ]
  }
}

resource hospitalEndpoint 'Microsoft.Network/privateEndpoints@2023-11-01' = {
  name: 'pe-hospital-score'
  location: location
  properties: {
    subnet: { id: hospital.properties.subnets[0].id }
    manualPrivateLinkServiceConnections: [
      { name: 'hospital-to-score', properties: { privateLinkServiceId: pls.id, requestMessage: 'T1-09 hospital: please approve' } }
    ]
  }
}

module hospitalVm 'probe-vm.bicep' = {
  name: 'vm-t109-hospital'
  params: {
    name: 'vm-t109-hospital'
    location: location
    subnetId: hospital.properties.subnets[0].id
    sshPublicKey: sshPublicKey
    vmSize: vmSize
  }
}
