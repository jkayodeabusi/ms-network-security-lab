// Steps 7 and 8 · One rule on the small analytics slice, and an alert if the daily cap is ever hit.
param location string
param workspaceName string
param workspaceId string

resource law 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = {
  name: workspaceName
}

resource rule 'Microsoft.SecurityInsights/alertRules@2024-03-01' = {
  name: guid(workspaceId, 't125-outbound')
  scope: law
  kind: 'Scheduled'
  properties: {
    displayName: 'T1-25 High-severity firewall event'
    description: 'Runs on the severity 7+ slice kept in the analytics tier.'
    severity: 'High'
    enabled: true
    query: 'FirewallAlerts_CL | summarize Events = count() by SourceIP, DestinationIP, Activity'
    queryFrequency: 'PT5M'
    queryPeriod: 'PT15M'
    triggerOperator: 'GreaterThan'
    triggerThreshold: 0
    suppressionEnabled: false
    suppressionDuration: 'PT1H'
    tactics: [ 'Exfiltration' ]
    entityMappings: [
      { entityType: 'IP', fieldMappings: [ { identifier: 'Address', columnName: 'DestinationIP' } ] }
    ]
  }
}

resource capAlert 'Microsoft.Insights/scheduledQueryRules@2023-12-01' = {
  name: 'alert-t125-daily-cap'
  location: location
  properties: {
    displayName: 'T1-25 Daily cap reached: security logs are being dropped'
    severity: 1
    enabled: true
    scopes: [ workspaceId ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    criteria: {
      allOf: [ {
        query: '_LogOperation | where Category == "Ingestion" and Detail has "OverQuota"'
        timeAggregation: 'Count'
        operator: 'GreaterThan'
        threshold: 0
      } ]
    }
    skipQueryValidation: true
  }
}
