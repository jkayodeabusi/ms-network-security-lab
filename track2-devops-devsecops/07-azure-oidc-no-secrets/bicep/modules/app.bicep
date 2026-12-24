// Step 4 · The app reads its own config with its own identity. The pipeline only deploys the pointer.
param location string
param tags object
param containerImage string
param appIdentityId string
param deployPrincipalId string
param aiEndpointUri string

resource env 'Microsoft.App/managedEnvironments@2025-01-01' = {
  name: 'cae-t207'
  location: location
  tags: tags
  properties: {} // no Log Analytics workspace in the lab, so no log cost
}

resource app 'Microsoft.App/containerApps@2025-01-01' = {
  name: 'ca-claims-assistant'
  location: location
  tags: tags
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${appIdentityId}': {} } }
  properties: {
    managedEnvironmentId: env.id
    configuration: {
      ingress: { external: true, targetPort: 80, allowInsecure: false }
      secrets: [
        { name: 'ai-endpoint', keyVaultUrl: aiEndpointUri, identity: appIdentityId }
      ]
    }
    template: {
      containers: [
        {
          name: 'claims-assistant'
          image: containerImage
          resources: { cpu: json('0.25'), memory: '0.5Gi' }
          env: [
            { name: 'AI_ENDPOINT', secretRef: 'ai-endpoint' }
            { name: 'RELEASE', value: 'none-yet' }
          ]
        }
      ]
      scale: { minReplicas: 0, maxReplicas: 1 }
    }
  }
}

// Container Apps Contributor on this one app. It includes listing the app's secrets (facts K7): approval matters.
var contributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '358470bc-b998-42bd-ab17-a7e34c199c0f')
resource deploys 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: app
  name: guid(app.id, deployPrincipalId, contributor)
  properties: { roleDefinitionId: contributor, principalId: deployPrincipalId, principalType: 'ServicePrincipal' }
}

output appName string = app.name
output appFqdn string = app.properties.configuration.ingress.fqdn
