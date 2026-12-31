// Step 2 · Azure Policy for AKS: the admission controls. THE BREAK-IT LINE is the effect (scripts/config.psd1).
// Built-in definitions, assigned to this resource group only.
param effect string
param registryLoginServer string

var excluded = ['kube-system', 'gatekeeper-system', 'azure-arc', 'azure-extensions-usage-system', 'mdc', 'aks-command']
var defs = 'Microsoft.Authorization/policyDefinitions'

resource noPrivileged 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 't114-no-privileged'
  properties: {
    displayName: 'T1-14 No privileged containers'
    policyDefinitionId: tenantResourceId(defs, '95edb821-ddaf-4404-9732-666045e056b4')
    parameters: { effect: { value: effect }, excludedNamespaces: { value: excluded } }
  }
}

// hostPath is left out of this list on purpose, so a pod can't mount the node's disk.
resource volumes 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 't114-volume-types'
  properties: {
    displayName: 'T1-14 No hostPath volumes'
    policyDefinitionId: tenantResourceId(defs, '16697877-1118-4fb1-9b65-9898ec2509ec')
    parameters: {
      effect: { value: effect }
      excludedNamespaces: { value: excluded }
      allowedVolumeTypes: { value: ['configMap', 'secret', 'projected', 'emptyDir', 'downwardAPI', 'persistentVolumeClaim', 'csi', 'ephemeral'] }
    }
  }
}

resource images 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 't114-allowed-images'
  properties: {
    displayName: 'T1-14 Images from our registry only'
    policyDefinitionId: tenantResourceId(defs, 'febd0533-8e55-448f-b837-bd0e06f16469')
    parameters: {
      effect: { value: effect }
      excludedNamespaces: { value: excluded }
      allowedContainerImagesRegex: { value: '^(${replace(registryLoginServer, '.', '\\.')}|mcr\\.microsoft\\.com)/.+$' }
    }
  }
}
