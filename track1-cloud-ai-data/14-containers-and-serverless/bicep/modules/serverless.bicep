// Steps 4 to 6 · The front end, the webhook and the workflow: identities instead of keys, and nobody gets in by default.
param prefix string
param suffix string
param location string
param appsSubnetId string
param registryName string
param allowedCallerCidr string
param webhookClientId string

var roles = 'Microsoft.Authorization/roleDefinitions'

// ── Step 4 · Container Apps: internal ingress, image pulled with a managed identity ──
resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = { name: registryName }

resource frontId 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${prefix}-front'
  location: location
}

resource pull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acr.id, frontId.id, 'acrpull')
  scope: acr
  properties: {
    principalId: frontId.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(roles, '7f951dda-4ed3-4680-a7ca-43fe172d538d')
  }
}

resource env 'Microsoft.App/managedEnvironments@2024-03-01' = {
  name: 'cae-${prefix}'
  location: location
  properties: {
    vnetConfiguration: { infrastructureSubnetId: appsSubnetId, internal: false }
    workloadProfiles: [{ name: 'Consumption', workloadProfileType: 'Consumption' }]
  }
}

resource front 'Microsoft.App/containerApps@2024-03-01' = {
  name: 'ca-${prefix}-front'
  location: location
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${frontId.id}': {} } }
  properties: {
    environmentId: env.id
    workloadProfileName: 'Consumption'
    configuration: {
      ingress: { external: false, targetPort: 8000, allowInsecure: false }
      registries: [{ server: acr.properties.loginServer, identity: frontId.id }]
    }
    template: {
      containers: [
        {
          name: 'front'
          image: '${acr.properties.loginServer}/base/python:3.12'
          command: ['python3', '-m', 'http.server', '8000']
          resources: { cpu: json('0.25'), memory: '0.5Gi' }
        }
      ]
      scale: { minReplicas: 0, maxReplicas: 1 }
    }
  }
  dependsOn: [pull]
}

// ── Step 5 · Function app (webhooks): Entra sign-in required, deny-by-default network rules ──
resource sa 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: '${prefix}func${suffix}'
  location: location
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: { allowSharedKeyAccess: false, allowBlobPublicAccess: false, minimumTlsVersion: 'TLS1_2' }
}
resource blob 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = { parent: sa, name: 'default' }
resource pkg 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = { parent: blob, name: 'deployments' }

resource plan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: 'plan-${prefix}'
  location: location
  kind: 'functionapp'
  sku: { tier: 'FlexConsumption', name: 'FC1' }
  properties: { reserved: true }
}

resource func 'Microsoft.Web/sites@2024-04-01' = {
  name: 'func-${prefix}-${suffix}'
  location: location
  kind: 'functionapp,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    functionAppConfig: {
      deployment: {
        storage: {
          type: 'blobContainer'
          value: '${sa.properties.primaryEndpoints.blob}deployments'
          authentication: { type: 'SystemAssignedIdentity' }
        }
      }
      runtime: { name: 'python', version: '3.12' }
      scaleAndConcurrency: { maximumInstanceCount: 40, instanceMemoryMB: 2048 }
    }
    siteConfig: {
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      appSettings: [{ name: 'AzureWebJobsStorage__accountName', value: sa.name }]
      ipSecurityRestrictionsDefaultAction: 'Deny'
      ipSecurityRestrictions: [{ name: 'allowed-caller', ipAddress: allowedCallerCidr, action: 'Allow', priority: 100 }]
      scmIpSecurityRestrictionsUseMain: true
    }
  }
}

resource funcStorage 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(sa.id, func.id, 'blobowner')
  scope: sa
  properties: {
    principalId: func.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(roles, 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b')
  }
}

resource auth 'Microsoft.Web/sites/config@2024-04-01' = if (!empty(webhookClientId)) {
  parent: func
  name: 'authsettingsV2'
  properties: {
    platform: { enabled: true }
    globalValidation: { requireAuthentication: true, unauthenticatedClientAction: 'Return401' }
    httpSettings: { requireHttps: true }
    identityProviders: {
      azureActiveDirectory: {
        enabled: true
        registration: {
          clientId: webhookClientId
          openIdIssuer: '${environment().authentication.loginEndpoint}${subscription().tenantId}/v2.0'
        }
        validation: { allowedAudiences: ['api://${webhookClientId}'] }
      }
    }
  }
}

// ── Step 6 · Logic App: its own identity, and only one caller range may trigger it ──
resource logic 'Microsoft.Logic/workflows@2019-05-01' = {
  name: 'logic-${prefix}-ticket'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    state: 'Enabled'
    accessControl: {
      triggers: { allowedCallerIpAddresses: [{ addressRange: allowedCallerCidr }] }
      contents: { allowedCallerIpAddresses: [{ addressRange: allowedCallerCidr }] }
    }
    definition: {
      '$schema': 'https://schema.management.azure.com/providers/Microsoft.Logic/schemas/2016-06-01/workflowdefinition.json#'
      contentVersion: '1.0.0.0'
      triggers: { manual: { type: 'Request', kind: 'Http', inputs: { schema: {} } } }
      actions: { Reply: { type: 'Response', inputs: { statusCode: 202 }, runAfter: {} } }
    }
  }
}

output containerAppName string = front.name
output functionHost string = func.properties.defaultHostName
output logicAppName string = logic.name
