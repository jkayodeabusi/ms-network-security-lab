// T1·02 · Just-in-Time Admin Access with Microsoft Entra Privileged Identity Management
// One deployment, two planes:
//   - Microsoft Graph (Graph Bicep): the PIM approvers group.                     -> Steps 2 and 3
//   - Azure: a stand-in "payment API" on a FREE App Service plan, the break-glass  -> Step 1
//     sign-in alert, the custom role (Step 4) and the Delete lock (Step 9).
// Deployed by scripts/deploy.ps1 Step 1. Everything else is Graph PowerShell or ARM REST in the scripts.
//
// COST: the App Service plan is F1 (free). Log Analytics bills per GB ingested; a dev tenant's sign-in logs are tiny,
// and the workspace has a 1 GB daily cap. The alert rule bills per rule per month (a few cents). Tear down after.

extension microsoftGraphV1

@description('Short prefix for every display name, so teardown can find what this lab made.')
param prefix string = 'T1-02'

param location string = resourceGroup().location

@description('UPNs of the people who approve PIM activations (created by deploy.ps1).')
@minLength(2)
param approverUpns array

@description('Object IDs of the break-glass accounts. The alert fires on ANY sign-in by these accounts.')
@minLength(1)
param breakGlassObjectIds array

@description('Object ID of the contractor test user, who gets the custom role instead of Owner.')
param contractorObjectId string

@description('Optional. Email for the alert action group. Leave empty to see alerts in the portal only.')
param alertEmail string = ''

// ── Step 2/3 · PIM approvers (Graph Bicep) ────────────────────────────────────
resource approverUsers 'Microsoft.Graph/users@v1.0' existing = [for upn in approverUpns: {
  userPrincipalName: upn
}]

resource approvers 'Microsoft.Graph/groups@v1.0' = {
  uniqueName: 'grp-t102-pim-approvers'
  displayName: '${prefix} PIM approvers'
  mailEnabled: false
  mailNickname: 'grp-t102-pim-approvers'
  securityEnabled: true
  description: 'Approves PIM activations for Global Administrator and Owner (T1-02 lab).'
  members: {
    relationships: [for i in range(0, length(approverUpns)): approverUsers[i].id]
    relationshipSemantics: 'replace'
  }
}

// ── Stand-in for production: the "payment API" ───────────────────────────────
var suffix = uniqueString(resourceGroup().id)

resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: 'asp-t102-${suffix}'
  location: location
  sku: { name: 'F1' } // free; deployment slots need Standard (S1), so the swap action is shown, not run
}

resource paymentApi 'Microsoft.Web/sites@2023-12-01' = {
  name: 'app-t102-payapi-${suffix}'
  location: location
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: { minTlsVersion: '1.2', ftpsState: 'Disabled' }
  }
}

// ── Step 1 · Break-glass sign-in alert ────────────────────────────────────────
// The Entra diagnostic setting that sends SigninLogs to this workspace is a PORTAL step (guide Step 1b):
// no documented template or API path was found for it (facts.md L1).
resource law 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'law-t102-${suffix}'
  location: location
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
    workspaceCapping: { dailyQuotaGb: 1 }
  }
}

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = if (!empty(alertEmail)) {
  name: 'ag-t102-breakglass'
  location: 'global'
  properties: {
    groupShortName: 't102bg'
    enabled: true
    emailReceivers: [ { name: 'secops', emailAddress: alertEmail, useCommonAlertSchema: true } ]
  }
}

var idList = join(map(breakGlassObjectIds, id => '"${id}"'), ', ')

resource breakGlassAlert 'Microsoft.Insights/scheduledQueryRules@2023-03-15-preview' = {
  name: 'alert-t102-breakglass-signin'
  location: location
  properties: {
    displayName: '${prefix} Break-glass account signed in'
    description: 'Fires on every sign-in by an emergency access account (Microsoft guidance: alert on every use).'
    severity: 0 // 0 = Critical
    enabled: true
    scopes: [ law.id ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    criteria: {
      allOf: [
        {
          query: 'SigninLogs | where UserId in (${idList}) | project TimeGenerated, UserPrincipalName, IPAddress, ResultType, AppDisplayName'
          timeAggregation: 'Count'
          operator: 'GreaterThan'
          threshold: 0
          failingPeriods: { numberOfEvaluationPeriods: 1, minFailingPeriodsToAlert: 1 }
        }
      ]
    }
    actions: { actionGroups: empty(alertEmail) ? [] : [ actionGroup.id ] }
  }
}

// ── Step 4 · Custom role instead of Owner ─────────────────────────────────────
module appOperator 'modules/custom-role.bicep' = {
  name: 't102-custom-role'
  params: {
    prefix: prefix
    principalId: contractorObjectId
  }
}

// ── Step 9 · Delete lock on "production" ──────────────────────────────────────
module lock 'modules/lock.bicep' = {
  name: 't102-lock'
  dependsOn: [ paymentApi, breakGlassAlert, appOperator ]
}

output approversGroupId string = approvers.id
output paymentApiName string = paymentApi.name
output workspaceName string = law.name
output customRoleId string = appOperator.outputs.roleDefinitionId
