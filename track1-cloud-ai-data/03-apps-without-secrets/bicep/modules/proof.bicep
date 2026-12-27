// A container that signs in twice with no secret, prints what worked, and stops. It never prints a token.
param location string
param name string
param identityId string
param identityClientId string
param appId string
param untrustedAppId string
param storageName string

resource proof 'Microsoft.ContainerInstance/containerGroups@2023-05-01' = {
  name: name
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: { '${identityId}': {} }
  }
  properties: {
    osType: 'Linux'
    restartPolicy: 'Never'
    containers: [
      {
        name: 'proof'
        properties: {
          image: 'mcr.microsoft.com/azure-cli:2.94.1'
          // Windows checkouts can carry CRLF line ends, which break a Linux shell.
          command: ['/bin/bash', '-c', replace(loadTextContent('../../scripts/proof.sh'), '\r', '')]
          environmentVariables: [
            { name: 'IDENTITY_CLIENT_ID', value: identityClientId }
            { name: 'APP_ID', value: appId }
            { name: 'UNTRUSTED_APP_ID', value: untrustedAppId }
            { name: 'TENANT_ID', value: tenant().tenantId }
            { name: 'STORAGE', value: storageName }
          ]
          resources: { requests: { cpu: 1, memoryInGB: json('1.5') } }
        }
      }
    ]
  }
}
