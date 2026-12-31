// Step 3 · AKS: private API server, Entra sign-in with Kubernetes RBAC, no local accounts,
// workload identity, network policy, and the Azure Policy add-on that enforces the admission rules.
param prefix string
param location string
param subnetId string
param adminGroupId string
param nodeVmSize string
param registryName string
param enableDefenderSensor bool

// The sensor's workspace. It must exist before AKS is validated, so deploy.ps1 creates it first, in the lab's group.
resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = {
  name: 'log-${prefix}-defender'
}

resource aks 'Microsoft.ContainerService/managedClusters@2025-05-01' = {
  name: 'aks-${prefix}'
  location: location
  sku: { name: 'Base', tier: 'Free' }
  identity: { type: 'SystemAssigned' }
  properties: {
    dnsPrefix: 'aks-${prefix}'
    enableRBAC: true
    disableLocalAccounts: true
    aadProfile: { managed: true, enableAzureRBAC: false, adminGroupObjectIDs: [adminGroupId] }
    apiServerAccessProfile: { enablePrivateCluster: true }
    oidcIssuerProfile: { enabled: true }
    securityProfile: {
      workloadIdentity: { enabled: true }
      // Step 2 · the Defender sensor: without it there are no runtime alerts
      defender: enableDefenderSensor ? {
        logAnalyticsWorkspaceResourceId: logs.id
        securityMonitoring: { enabled: true }
      } : null
    }
    addonProfiles: { azurepolicy: { enabled: true } }
    networkProfile: {
      networkPlugin: 'azure'
      networkPluginMode: 'overlay'
      networkDataplane: 'cilium'
      networkPolicy: 'cilium'
      podCidr: '192.168.0.0/16'
      serviceCidr: '172.16.0.0/16'
      dnsServiceIP: '172.16.0.10'
    }
    agentPoolProfiles: [
      {
        name: 'system'
        mode: 'System'
        count: 2
        vmSize: nodeVmSize
        osType: 'Linux'
        vnetSubnetID: subnetId
      }
    ]
  }
}

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = { name: registryName }

// The nodes pull with their own identity. No registry password anywhere.
resource pull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acr.id, aks.id, 'acrpull')
  scope: acr
  properties: {
    principalId: aks.properties.identityProfile.kubeletidentity.objectId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d')
  }
}

output name string = aks.name
output oidcIssuer string = aks.properties.oidcIssuerProfile.issuerURL
