// Runs the simulated agent once in a container, then it stops. Cents per run. It prints results, never a token.
param location string = resourceGroup().location
param name string

@description('agent = sign in as an agent identity through its blueprint. old = sign in as the old app registration.')
@allowed(['agent', 'old'])
param mode string

@description('App (client) ID of the blueprint, or of the old app.')
param clientId string

@description('ID of the agent identity. Empty in old mode.')
param agentId string = ''

@description('Object ID of the agent\'s own user account. Empty in old mode.')
param accountId string = ''

param loanSiteId string
param boardSiteId string

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: 'id-t104-agents'
}

resource run 'Microsoft.ContainerInstance/containerGroups@2023-05-01' = {
  name: name
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: { '${identity.id}': {} }
  }
  properties: {
    osType: 'Linux'
    restartPolicy: 'Never'
    containers: [
      {
        name: 'agent'
        properties: {
          image: 'mcr.microsoft.com/azure-cli:2.94.1'
          // Windows checkouts can carry CRLF line ends, which break a Linux shell.
          command: ['/bin/bash', '-c', replace(loadTextContent('../scripts/agent.sh'), '\r', '')]
          environmentVariables: [
            { name: 'IDENTITY_CLIENT_ID', value: identity.properties.clientId }
            { name: 'TENANT_ID', value: tenant().tenantId }
            { name: 'MODE', value: mode }
            { name: 'CLIENT_ID', value: clientId }
            { name: 'AGENT_ID', value: agentId }
            { name: 'ACCOUNT_ID', value: accountId }
            { name: 'LOAN_SITE', value: loanSiteId }
            { name: 'BOARD_SITE', value: boardSiteId }
          ]
          resources: { requests: { cpu: 1, memoryInGB: json('1.5') } }
        }
      }
    ]
  }
}
