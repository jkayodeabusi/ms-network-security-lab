// Steps 1 and 2 · Where the traces go, the alert that wakes somebody up, and the dashboard.
param location string
param tags object

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-t219-velvetrow'
  location: location
  tags: tags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30, workspaceCapping: { dailyQuotaGb: 1 } }
}

resource insights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-t219-velvetrow'
  location: location
  tags: tags
  kind: 'web'
  properties: { Application_Type: 'web', WorkspaceResourceId: workspace.id }
}

// THE ALERT: what a visitor feels, not what a server feels. p95 = 95 of 100 pages are faster than this.
resource slow 'Microsoft.Insights/scheduledQueryRules@2023-12-01' = {
  name: 'alert-t219-shop-slow'
  location: location
  tags: tags
  properties: {
    displayName: 'The shop is slow'
    description: 'p95 of the show pages is over 500 ms, over 5 minutes'
    severity: 1
    enabled: true
    scopes: [insights.id]
    evaluationFrequency: 'PT5M'   // PT1M is refused while the table has no data yet (seen live 2026-12-25)
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      allOf: [
        {
          query: 'requests | where cloud_RoleName == "shop" and url has "/show/" | summarize p95 = percentile(duration, 95) by bin(timestamp, 5m)'
          timeAggregation: 'Maximum'
          metricMeasureColumn: 'p95'
          operator: 'GreaterThan'
          threshold: 500
          failingPeriods: { numberOfEvaluationPeriods: 1, minFailingPeriodsToAlert: 1 }
        }
      ]
    }
  }
}

var tiles = [
  { title: 'Pages: p95 per minute', viz: 'timechart', q: 'requests | where cloud_RoleName == "shop" and url has "/show/" | summarize p95_ms = percentile(duration, 95) by bin(timestamp, 1m)' }
  { title: 'p95 by release', viz: 'table', q: 'requests | where cloud_RoleName == "shop" and url has "/show/" | summarize pages = count(), p95_ms = round(percentile(duration, 95)), since = min(timestamp) by release = application_Version | order by since asc' }
  { title: 'Calls behind one page', viz: 'timechart', q: 'dependencies | where cloud_RoleName == "shop" and target has "seats" | summarize calls_per_page = 1.0 * count() / dcount(operation_Id) by bin(timestamp, 1m)' }
  { title: 'Errors by service', viz: 'timechart', q: 'exceptions | summarize errors = count() by cloud_RoleName, bin(timestamp, 1m)' }
]

var items = [for (t, i) in tiles: {
  type: 3
  name: 'tile-${i}'
  customWidth: '50'
  content: { version: 'KqlItem/1.0', query: t.q, size: 1, title: t.title, timeContext: { durationMs: 3600000 }, queryType: 0, resourceType: 'microsoft.insights/components', visualization: t.viz }
}]

resource board 'Microsoft.Insights/workbooks@2023-06-01' = {
  name: guid(resourceGroup().id, 't219-board')
  location: location
  tags: tags
  kind: 'shared'
  properties: {
    displayName: 'Velvet Row · tonight'
    category: 'workbook'
    sourceId: insights.id
    serializedData: string({
      version: 'Notebook/1.0'
      items: items
    })
  }
}

output insightsName string = insights.name
output insightsAppId string = insights.properties.AppId
