// T1·08 · Step 2: the Front Door WAF policies. Custom rules run first, then the managed rule sets.
param prefix string
param mode string = 'Prevention'

@description('Country codes allowed to reach the shop. Empty = no geo rule. ZZ (unknown) is always added.')
param allowedCountries array = []

@description('Sign-in attempts per client IP per minute, per edge location. Under about 200 some extra requests get through.')
param loginPerMinute int = 100

@description('All requests per client IP per 5 minutes, per edge location.')
param allPerFiveMinutes int = 1500

var geoRule = empty(allowedCountries) ? [] : [
  {
    name: 'OnlyOurCountries'
    priority: 10
    ruleType: 'MatchRule'
    action: 'Block'
    matchConditions: [
      { matchVariable: 'SocketAddr', operator: 'GeoMatch', negateCondition: true, matchValue: union(allowedCountries, [ 'ZZ' ]) }
    ]
  }
]

var rateRules = [
  {
    name: 'LimitSignIns'
    priority: 20
    ruleType: 'RateLimitRule'
    rateLimitDurationInMinutes: 1
    rateLimitThreshold: loginPerMinute
    action: 'Block'
    matchConditions: [ { matchVariable: 'RequestUri', operator: 'Contains', matchValue: [ '/login' ], transforms: [ 'Lowercase' ] } ]
  }
  {
    name: 'LimitEveryone'
    priority: 30
    ruleType: 'RateLimitRule'
    rateLimitDurationInMinutes: 5
    rateLimitThreshold: allPerFiveMinutes
    action: 'Block'
    matchConditions: [ { matchVariable: 'RequestHeader', selector: 'Host', operator: 'GreaterThanOrEqual', matchValue: [ '0' ], transforms: [] } ]
  }
]

var managed = [
  { ruleSetType: 'Microsoft_DefaultRuleSet', ruleSetVersion: '2.1', ruleSetAction: 'Block' }
  { ruleSetType: 'Microsoft_BotManagerRuleSet', ruleSetVersion: '1.1' }
]

// The web pages: scripted HTTP clients (curl, SDKs, attack tools) have no business here, so block them.
var webManaged = [
  managed[0]
  union(managed[1], {
    ruleGroupOverrides: [
      {
        ruleGroupName: 'UnknownBots'
        rules: [
          { ruleId: 'Bot300200', enabledState: 'Enabled', action: 'Block' }
          { ruleId: 'Bot300300', enabledState: 'Enabled', action: 'Block' }
        ]
      }
    ]
  })
]

resource web 'Microsoft.Network/FrontDoorWebApplicationFirewallPolicies@2024-02-01' = {
  name: '${replace(prefix, '-', '')}wafweb'
  location: 'global'
  sku: { name: 'Premium_AzureFrontDoor' }
  properties: {
    policySettings: { enabledState: 'Enabled', mode: mode, requestBodyCheck: 'Enabled' }
    customRules: { rules: concat(geoRule, rateRules) }
    managedRules: { managedRuleSets: webManaged }
  }
}

// The public API: its real callers ARE scripts and SDKs, so it keeps the default bot actions.
// Token checks and per-key limits happen in API Management.
resource api 'Microsoft.Network/FrontDoorWebApplicationFirewallPolicies@2024-02-01' = {
  name: '${replace(prefix, '-', '')}wafapi'
  location: 'global'
  sku: { name: 'Premium_AzureFrontDoor' }
  properties: {
    policySettings: { enabledState: 'Enabled', mode: mode, requestBodyCheck: 'Enabled' }
    customRules: { rules: concat(geoRule, [ rateRules[1] ]) }
    managedRules: { managedRuleSets: managed }
  }
}

output webPolicyId string = web.id
output apiPolicyId string = api.id
