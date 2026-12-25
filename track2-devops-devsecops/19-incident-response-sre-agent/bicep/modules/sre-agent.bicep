// Step 8 · The real Azure SRE Agent. PAID while it exists. Not deployed by default, and not run by us (facts S-lines).
param location string
param tags object
param insightsName string
param groupId string

resource insights 'Microsoft.Insights/components@2020-02-02' existing = { name: insightsName }

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: 'id-t219-sre-agent'
  location: location
  tags: tags
}

resource agent 'Microsoft.App/agents@2026-01-01' = {
  name: 'sre-t219-velvetrow'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned, UserAssigned', userAssignedIdentities: { '${identity.id}': {} } }
  properties: {
    // THE ONE SETTING: Review asks a person. Low access: it can read, not change.
    actionConfiguration: { mode: 'Review', accessLevel: 'Low', identity: identity.id }
    knowledgeGraphConfiguration: { identity: identity.id, managedResources: [groupId] }
    logConfiguration: { applicationInsightsConfiguration: { appId: insights.properties.AppId, connectionString: insights.properties.ConnectionString } }
  }
}
