<#
.SYNOPSIS
    T1·08 · reads the settings back and sends a few harmless requests. PASS or FAIL per step.
#>
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Invoke-Az account set --subscription $cfg.SubscriptionId | Out-Null
$o = Get-LabOutputs
$script:pass = 0; $script:fail = 0

function Test-Step {
    param($Step, $Name, [bool] $Ok, $Detail = '')
    if ($Ok) { $script:pass++; Write-Host "PASS  Step $Step  $Name" -ForegroundColor Green }
    else { $script:fail++; Write-Host "FAIL  Step $Step  $Name  ($Detail)" -ForegroundColor Red }
}

Write-Host 'MANUAL  Step 1  the load balancer decision tree (guide)'

$waf = Invoke-Az resource show -g $cfg.ResourceGroup -n "$($cfg.Prefix.Replace('-',''))wafweb" --resource-type Microsoft.Network/frontDoorWebApplicationFirewallPolicies
$sets = @($waf.properties.managedRules.managedRuleSets.ruleSetType)
Test-Step 2 'WAF is in Prevention mode' ($waf.properties.policySettings.mode -eq 'Prevention') $waf.properties.policySettings.mode
Test-Step 2 'Default rule set and Bot Manager are on' (($sets -contains 'Microsoft_DefaultRuleSet') -and ($sets -contains 'Microsoft_BotManagerRuleSet')) ($sets -join ',')
Test-Step 2 'Sign-in rate limit exists' (@($waf.properties.customRules.rules | Where-Object ruleType -eq 'RateLimitRule').name -contains 'LimitSignIns')
$c = Get-HttpCode -Url "$($o.shopUrl)/"
Test-Step 2 'The shop answers through Front Door' ($c -eq 200) "HTTP $c"
$c = Get-HttpCode -Url "$($o.shopUrl)/?q=%27%20OR%201%3D1--"
Test-Step 2 'An SQL injection probe is blocked' ($c -eq 403) "HTTP $c"
$c = Get-HttpCode -Url "$($o.shopUrl)/prices" -UserAgent 'python-requests/2.32'
Test-Step 2 'A scripted client is blocked on the web pages' ($c -eq 403) "HTTP $c"

$site = Invoke-Az resource show --ids $o.shopAppId
Test-Step 3 'The shop has no public endpoint' ($site.properties.publicNetworkAccess -eq 'Disabled') "publicNetworkAccess=$($site.properties.publicNetworkAccess)"
$pe = @(Invoke-Az network private-endpoint-connection list --id $o.shopAppId) | ForEach-Object { $_.properties.privateLinkServiceConnectionState.status }
Test-Step 3 'The Front Door private endpoint is approved' (@($pe) -contains 'Approved') (@($pe) -join ',')
$c = Get-HttpCode -Url "$($o.shopDirectUrl)/"
Test-Step 3 'Going around Front Door gets nothing' ($c -ne 200) "HTTP $c"

if ($cfg.EnablePortal) {
    $gwWaf = Invoke-Az resource show -g $cfg.ResourceGroup -n "$($cfg.Prefix)-gw-waf" --resource-type Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies
    Write-Host "INFO  Step 4  gateway WAF mode: $($gwWaf.properties.policySettings.mode)"
    $c = Get-HttpCode -Url "$($o.portalUrl)/" -SkipCertificateCheck
    Test-Step 4 'The partner portal answers through the gateway' ($c -eq 200) "HTTP $c"
    $c = Get-HttpCode -Url "$($o.portalDirectUrl)/"
    Test-Step 4 'The portal app refuses direct visitors' ($c -eq 403) "HTTP $c"
} else { Write-Host 'SKIP    Step 4  EnablePortal is off' }

$config = Invoke-Az resource show --ids "$($o.shopAppId)/config/web"
$rule = @($config.properties.ipSecurityRestrictions) | Where-Object { $_.ipAddress -eq 'AzureFrontDoor.Backend' }
$fdid = (Invoke-Az resource show -g $cfg.ResourceGroup -n "$($cfg.Prefix)-afd" --resource-type Microsoft.Cdn/profiles).properties.frontDoorId
Test-Step 5 'Second lock: unmatched traffic is denied' ($config.properties.ipSecurityRestrictionsDefaultAction -eq 'Deny') $config.properties.ipSecurityRestrictionsDefaultAction
Test-Step 5 'Second lock: only OUR Front Door ID is allowed' ([bool]$rule -and @($rule.headers.'x-azure-fdid') -contains $fdid) 'rule or header missing'

if ($cfg.EnableApi) {
    $u = "$($o.apiUrl)/catalogue/prices"
    $c = Get-HttpCode -Url $u
    Test-Step 6 'API without a token is refused' ($c -eq 401) "HTTP $c"
    $c = Get-HttpCode -Url $u -Header "Authorization: Bearer $(New-LabToken -Subject 'verify')"
    Test-Step 6 'API with a token answers' ($c -eq 200) "HTTP $c"
    $c = Get-HttpCode -Url "$($o.apiDirectUrl)/catalogue/prices" -Header "Authorization: Bearer $(New-LabToken -Subject 'verify')"
    Test-Step 6 'API called around Front Door is refused' ($c -eq 403) "HTTP $c"
} else { Write-Host 'SKIP    Step 6  EnableApi is off' }

if ($cfg.EnableDdosIp) {
    $pip = Invoke-Az resource show -g $cfg.ResourceGroup -n "$($cfg.Prefix)-gw-ip" --resource-type Microsoft.Network/publicIPAddresses
    Test-Step 7 'DDoS IP Protection is on the gateway IP' ($pip.properties.ddosSettings.protectionMode -eq 'Enabled') $pip.properties.ddosSettings.protectionMode
} else { Write-Host 'SKIP    Step 7  DDoS IP Protection is off (a decision in the guide)' }

Write-Host "`n$($script:pass) PASS, $($script:fail) FAIL"
if ($script:fail) { exit 1 }
