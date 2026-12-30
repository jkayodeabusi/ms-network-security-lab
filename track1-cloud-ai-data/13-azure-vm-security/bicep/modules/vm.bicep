// Step 3 · Trusted launch, encryption at host and a baseline audit.
param location string
param tags object
param vmSize string
param subnetId string
param adminUsername string
@secure()
param adminPassword string

var vmName = 'vm-t113-files'

resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' = {
  name: 'nic-${vmName}'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      { name: 'ipconfig1', properties: { subnet: { id: subnetId }, privateIPAllocationMethod: 'Dynamic' } }
    ]
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: vmName
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: vmSize }
    securityProfile: {
      securityType: 'TrustedLaunch'
      uefiSettings: { secureBootEnabled: true, vTpmEnabled: true }
      // Temp disk and caches are encrypted too. Azure Disk Encryption retires 2028-09-15.
      encryptionAtHost: true
    }
    storageProfile: {
      imageReference: {
        publisher: 'MicrosoftWindowsServer'
        offer: 'WindowsServer'
        sku: '2022-datacenter-azure-edition'
        version: 'latest'
      }
      osDisk: { createOption: 'FromImage', deleteOption: 'Delete', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    osProfile: {
      computerName: 't113files'
      adminUsername: adminUsername
      adminPassword: adminPassword
      windowsConfiguration: { patchSettings: { patchMode: 'AutomaticByPlatform' }, provisionVMAgent: true }
    }
    networkProfile: { networkInterfaces: [{ id: nic.id, properties: { deleteOption: 'Delete' } }] }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}

// Integrity monitoring: the boot chain is attested.
resource attestation 'Microsoft.Compute/virtualMachines/extensions@2024-07-01' = {
  parent: vm
  name: 'GuestAttestation'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Security.WindowsAttestation'
    type: 'GuestAttestation'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: true
    settings: {
      AttestationConfig: {
        MaaSettings: { maaEndpoint: '', maaTenantName: 'GuestAttestation' }
        AscSettings: { ascReportingEndpoint: '', ascReportingFrequency: '' }
        useCustomToken: 'false'
        disableAlerts: 'false'
      }
    }
  }
}

resource machineConfig 'Microsoft.Compute/virtualMachines/extensions@2024-07-01' = {
  parent: vm
  name: 'AzurePolicyforWindows'
  location: location
  dependsOn: [attestation]
  properties: {
    publisher: 'Microsoft.GuestConfiguration'
    type: 'ConfigurationforWindows'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: true
  }
}

// Audit only: it reports drift from the Windows security baseline, it changes nothing.
resource baseline 'Microsoft.GuestConfiguration/guestConfigurationAssignments@2024-04-05' = {
  scope: vm
  name: 'AzureWindowsBaseline'
  location: location
  dependsOn: [machineConfig]
  properties: {
    guestConfiguration: {
      name: 'AzureWindowsBaseline'
      version: '1.*'
      assignmentType: 'Audit'
    }
  }
}

output vmId string = vm.id
output vmName string = vm.name
