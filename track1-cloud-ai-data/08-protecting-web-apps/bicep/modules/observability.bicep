// T1·08 · where the WAF writes what it did. Every "blocked" claim in the episode is read from here.
param prefix string
param location string

resource law 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: '${prefix}-logs'
  location: location
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}

output workspaceId string = law.id
output workspaceName string = law.name
