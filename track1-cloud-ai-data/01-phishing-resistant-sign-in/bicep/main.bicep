// T1·01 · Phishing-Resistant Sign-In with Microsoft Entra Passkeys and Conditional Access · Step 1 · the groups every policy targets
//
// Microsoft Graph Bicep (v1.0). It deploys Entra groups, not Azure resources. The resource group you deploy into only
// runs the deployment and stays empty.
// Users can't be created in Graph Bicep (users@v1.0 is read-only), so scripts/deploy.ps1 creates the pilot users first,
// and this file references them as `existing`.

extension microsoftGraphV1

@description('UPNs of the pilot claims agents (created by deploy.ps1 Step 1).')
param pilotUserUpns array

@description('UPNs of your EXISTING emergency-access (break-glass) accounts. These are excluded from every CA policy.')
@minLength(1)
param breakGlassUpns array

@description('Prefix used in display names, so teardown can find everything.')
param prefix string = 'T1-01'

// Step 1a · look up the users (read-only references)
resource pilotUsers 'Microsoft.Graph/users@v1.0' existing = [for upn in pilotUserUpns: {
  userPrincipalName: upn
}]

resource breakGlassUsers 'Microsoft.Graph/users@v1.0' existing = [for upn in breakGlassUpns: {
  userPrincipalName: upn
}]

// Step 1b · the pilot group: who gets passkeys, TAP, no SMS, compliant-device and phishing-resistant CA
resource claimsPilot 'Microsoft.Graph/groups@v1.0' = {
  uniqueName: 'grp-t101-claims-pilot'
  displayName: '${prefix} Claims pilot'
  description: 'T1-01 lab: claims agents in the phishing-resistant pilot'
  mailEnabled: false
  mailNickname: 'grp-t101-claims-pilot'
  securityEnabled: true
  members: {
    relationships: [for i in range(0, length(pilotUserUpns)): pilotUsers[i].id]
    relationshipSemantics: 'replace'
  }
}

// Step 1c · the break-glass group: the ONLY exclusion any CA policy in this lab is allowed to have
resource breakGlass 'Microsoft.Graph/groups@v1.0' = {
  uniqueName: 'grp-t101-breakglass'
  displayName: '${prefix} Break-glass (CA exclusion)'
  description: 'T1-01 lab: emergency-access accounts excluded from Conditional Access. Monitor every sign-in.'
  mailEnabled: false
  mailNickname: 'grp-t101-breakglass'
  securityEnabled: true
  members: {
    relationships: [for i in range(0, length(breakGlassUpns)): breakGlassUsers[i].id]
    relationshipSemantics: 'replace'
  }
}

output claimsPilotGroupId string = claimsPilot.id
output breakGlassGroupId string = breakGlass.id
