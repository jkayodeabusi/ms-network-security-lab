// T1·04 · The "before" state: Cresswick Bank on the day of the incident. Deployed by scripts/plant-before.ps1.
//   - Two Microsoft 365 groups. Each one brings a SharePoint site: loan applications, and board papers.
//   - The loan intake agent, built the OLD way: a plain app registration with Sites.ReadWrite.All for the whole tenant.
//   - It signs in with a managed identity, so the lab never creates a secret. The problem here isn't a secret. It's the size of the key.
extension microsoftGraphV1

param prefix string = 'T1-04'
param location string = resourceGroup().location

@description('Object ID of the person running the lab. Owner and member of both groups, so they can add the sample files.')
param operatorId string

var graphAppId = '00000003-0000-0000-c000-000000000000' // Microsoft Graph, the same in every tenant

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-t104-agents'
  location: location
}

resource loans 'Microsoft.Graph/groups@v1.0' = {
  uniqueName: 'grp-t104-loan-applications'
  displayName: '${prefix} Loan applications'
  mailNickname: 't104-loan-applications'
  mailEnabled: true
  securityEnabled: false
  groupTypes: ['Unified'] // a Microsoft 365 group, so it gets a SharePoint site
  visibility: 'Private'
  owners: { relationships: [operatorId] }
  members: { relationships: [operatorId] }
}

resource board 'Microsoft.Graph/groups@v1.0' = {
  uniqueName: 'grp-t104-board-papers'
  displayName: '${prefix} Board papers'
  mailNickname: 't104-board-papers'
  mailEnabled: true
  securityEnabled: false
  groupTypes: ['Unified']
  visibility: 'Private'
  owners: { relationships: [operatorId] }
  members: { relationships: [operatorId] }
}

module oldAgent 'modules/old-agent.bicep' = {
  name: 't104-old-agent'
  params: { prefix: prefix, graphAppId: graphAppId, identityPrincipalId: identity.properties.principalId }
}

output identityPrincipalId string = identity.properties.principalId
output loansGroupId string = loans.id
output boardGroupId string = board.id
