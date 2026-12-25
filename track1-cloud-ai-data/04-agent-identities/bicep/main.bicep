// T1·04 · Securing AI Agent Identities with Microsoft Entra Agent ID · the part Bicep can build.
//   Step 3: the sponsor group. The rest of the agent (blueprint, agent identity) goes through Microsoft Graph in
//   scripts/deploy.ps1, because Graph Bicep has no agent identity types (checked 2026-12-25).
//
// COST: groups and identities are free.
extension microsoftGraphV1

param prefix string = 'T1-04'

@description('Object IDs of the people who answer for the agents. At least two: one person can leave.')
@minLength(2)
param sponsorIds string[]

param operatorId string

// It has to be a Microsoft 365 group. Entra doesn't accept a security group with assigned members as a sponsor.
resource sponsors 'Microsoft.Graph/groups@v1.0' = {
  uniqueName: 'grp-t104-agent-sponsors'
  displayName: '${prefix} Agent sponsors'
  description: 'The people who answer for the bank\'s AI agents. Add the next person before the last one leaves.'
  mailNickname: 't104-agent-sponsors'
  mailEnabled: true
  securityEnabled: false
  groupTypes: ['Unified']
  visibility: 'Private'
  owners: { relationships: [operatorId] }
  members: { relationships: sponsorIds }
}

output sponsorGroupId string = sponsors.id
