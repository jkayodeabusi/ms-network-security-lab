// T1·26 · Automated incident response with a human on the trigger. One resource group.
targetScope = 'resourceGroup'

param location string = resourceGroup().location
@description('Object ID of the person running the lab (sends the made-up events).')
param operatorObjectId string
@description('Object ID of the "Azure Security Insights" service principal, which runs playbooks for automation rules.')
param sentinelSpObjectId string
@description('Mailbox that receives the approval email.')
param approver string
@description('The only accounts the playbook may act on.')
param allowedUsers array
@secure()
@description('Random, made per deploy and never stored. No VM has a public address.')
param adminPassword string
param vmSize string = 'Standard_F1als_v7'
@description('Step 8 · false is the break-it: clinical devices are cut off without asking anyone.')
param requireApproval bool = true

module siem 'modules/siem.bicep' = {
  name: 'siem'
  params: { location: location, operatorObjectId: operatorObjectId }
}

module ward 'modules/devices.bicep' = {
  name: 'devices'
  params: { location: location, adminPassword: adminPassword, vmSize: vmSize }
}

module playbook 'modules/playbook.bicep' = {
  name: 'playbook'
  params: {
    location: location
    workspaceName: siem.outputs.workspaceName
    ruleId: siem.outputs.ruleId
    sentinelSpObjectId: sentinelSpObjectId
    approver: approver
    allowedUsers: allowedUsers
    requireApproval: requireApproval
    deviceNsgNames: ward.outputs.isolatableNsgNames
  }
}

output endpoint string = siem.outputs.endpoint
output dcrImmutableId string = siem.outputs.immutableId
output workspaceId string = siem.outputs.workspaceId
output playbookPrincipalId string = playbook.outputs.principalId
