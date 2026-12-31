// T1·25 · Cost-effective SIEM with Microsoft Sentinel. Deploys into one resource group.
targetScope = 'resourceGroup'

@description('Object ID of the person running the lab (roles to read Sentinel and send the custom log).')
param operatorObjectId string
param location string = resourceGroup().location
@secure()
@description('Random, made per deploy and never stored. The VMs accept no inbound traffic.')
param adminPassword string
param vmSize string = 'Standard_F1als_v7'
@description('Daily ingestion cap in GB. A safety net against a runaway source, not a way to save money.')
@minValue(1)
param dailyCapGb int = 1
param enableWindowsVm bool = false

var workspaceName = 'law-t125-fernleigh'

module siem 'modules/workspace.bicep' = {
  name: 'workspace'
  params: {
    name: workspaceName
    location: location
    dailyCapGb: dailyCapGb
    operatorObjectId: operatorObjectId
  }
}

module collect 'modules/collection.bicep' = {
  name: 'collection'
  params: {
    location: location
    workspaceId: siem.outputs.workspaceId
    operatorObjectId: operatorObjectId
    enableWindows: enableWindowsVm
  }
}

module hosts 'modules/hosts.bicep' = {
  name: 'hosts'
  params: {
    location: location
    adminPassword: adminPassword
    vmSize: vmSize
    enableWindows: enableWindowsVm
    linuxDcrId: collect.outputs.linuxDcrId
    windowsDcrId: collect.outputs.windowsDcrId
  }
}

module detect 'modules/detection.bicep' = {
  name: 'detection'
  params: {
    location: location
    workspaceName: workspaceName
    workspaceId: siem.outputs.workspaceId
  }
  dependsOn: [ collect ]
}

output workspace string = workspaceName
output linuxVm string = hosts.outputs.linuxVm
output windowsVm string = hosts.outputs.windowsVm
output customEndpoint string = collect.outputs.customEndpoint
output customDcrImmutableId string = collect.outputs.customImmutableId
