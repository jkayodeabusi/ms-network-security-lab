// T1·03 · Securing Azure Workload Identities with Managed Identities and Federated Credentials
// One deployment, two planes:
//   - Azure: a user-assigned managed identity, a storage account with keys switched off, one read role.   -> Step 5
//   - Microsoft Graph: the payroll sync app, and a federated credential that trusts that identity.         -> Step 6
//   - Optional: a container that proves both sign-ins with no secret, then stops.                         -> Step 6
// Deployed by scripts/deploy.ps1.
//
// COST: identities, app registrations and federated credentials are free. The storage account is empty (cents a month at
// most). The proof container runs for a minute or two and stops. Tear down after.

extension microsoftGraphV1

param prefix string = 'T1-03'
param location string = resourceGroup().location

@description('Runs the proof container. deploy.ps1 turns this on for its second pass, once the federated credential has replicated.')
param runProof bool = false

@description('Client ID of the simulated AI app. The proof tries to sign in as it, and must be refused.')
param untrustedAppId string = ''

@description('Changes the container name, so every proof run is a fresh container.')
param proofRun string = 'a'

var suffix = uniqueString(resourceGroup().id)

// ── Step 5 · The identity Azure looks after ──────────────────────────────────
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-t103-payroll-sync'
  location: location
}

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stt103${suffix}'
  location: location
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    allowSharedKeyAccess: false // no account keys and no key-based SAS: Entra ID is the only way in
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource blob 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storage
  name: 'default'
}

resource payslips 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blob
  name: 'payslips'
}

var blobDataReader = '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1' // built-in role: Storage Blob Data Reader

resource read 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(payslips.id, identity.id, blobDataReader)
  scope: payslips // one container, not the account
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobDataReader)
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// ── Step 6 · The app trusts the identity, not a secret ───────────────────────
module payrollApp 'modules/payroll-app.bicep' = {
  name: 't103-payroll-app'
  params: { prefix: prefix }
}

module trust 'modules/trust.bicep' = {
  name: 't103-trust'
  params: { identityPrincipalId: identity.properties.principalId }
  dependsOn: [payrollApp]
}

module proof 'modules/proof.bicep' = if (runProof) {
  name: 't103-proof'
  params: {
    location: location
    name: 'ci-t103-proof-${proofRun}'
    identityId: identity.id
    identityClientId: identity.properties.clientId
    appId: payrollApp.outputs.appId
    untrustedAppId: untrustedAppId
    storageName: storage.name
  }
  dependsOn: [trust, read]
}

output identityName string = identity.name
output identityPrincipalId string = identity.properties.principalId
output storageName string = storage.name
output appId string = payrollApp.outputs.appId
output servicePrincipalId string = payrollApp.outputs.servicePrincipalId
