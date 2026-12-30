// T1·13 · One law-firm server: no public address, a free Bastion, a locked-down boot chain,
// and backups that one stolen admin account cannot switch off.
targetScope = 'subscription'

param location string = 'swedencentral'
param workRg string = 'rg-t113-work'
param guardRg string = 'rg-t113-guard'
param vmSize string = 'Standard_D2als_v6'
param adminUsername string = 'labadmin'

@secure()
param adminPassword string

@description('Paid: needs Defender for Servers Plan 2 on the subscription. Off by default.')
param enableJit bool = false

param tags object = { lab: 't1-13' }

resource work 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: workRg
  location: location
  tags: tags
}

// The Resource Guard sits in its own resource group, so the backup admin gets no rights on it.
resource guard 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: guardRg
  location: location
  tags: tags
}

module network 'modules/network.bicep' = {
  name: 't113-network'
  scope: work
  params: { location: location, tags: tags }
}

module vm 'modules/vm.bicep' = {
  name: 't113-vm'
  scope: work
  params: {
    location: location
    tags: tags
    vmSize: vmSize
    subnetId: network.outputs.subnetId
    adminUsername: adminUsername
    adminPassword: adminPassword
  }
}

module vault 'modules/vault.bicep' = {
  name: 't113-vault'
  scope: work
  params: { location: location, tags: tags }
}

module resourceGuard 'modules/resource-guard.bicep' = {
  name: 't113-guard'
  scope: guard
  params: { location: location, tags: tags }
}

module jit 'modules/jit.bicep' = if (enableJit) {
  name: 't113-jit'
  scope: work
  params: { location: location, vmId: vm.outputs.vmId }
}

output vmName string = vm.outputs.vmName
output vaultName string = vault.outputs.vaultName
output resourceGuardId string = resourceGuard.outputs.resourceGuardId
