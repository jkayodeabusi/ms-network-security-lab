# Offline check: runs the real scripts against a pretend Azure CLI. Nothing leaves this PC.
#   .\tests\offline-mock.ps1            healthy: verify should report 0 FAIL
#   .\tests\offline-mock.ps1 -Broken    break-it: the policy effect is Disabled
param([switch] $Broken)
$global:MockBroken = [bool]$Broken
$lab = Split-Path -Parent $PSScriptRoot
$state = Join-Path $lab 'state'
$local = Join-Path $lab 'scripts/config.local.psd1'
if ((Test-Path $local) -or (Test-Path (Join-Path $state 'outputs.json'))) { throw 'A real config or real outputs exist. Not overwriting them.' }
New-Item -ItemType Directory $state -Force | Out-Null
Set-Content $local "@{ TenantId = 'mock-tenant'; SubscriptionId = 'mock-sub'; AllowedCallerCidr = '203.0.113.7/32' }"
Set-Content (Join-Path $state 'outputs.json') '{"clusterName":"aks-t114","registryName":"acr","loginServer":"acr.azurecr.io","modelStorageName":"st","modelClientId":"cid","functionHost":"func-x.invalid","logicAppName":"logic","containerAppName":"ca"}'

function global:Invoke-WebRequest { [pscustomobject]@{ StatusCode = 401 } }
function global:az {
    $global:LASTEXITCODE = 0
    $line = $args -join ' '
    $effect = if ($global:MockBroken) { 'Disabled' } else { 'Deny' }
    switch -Regex ($line) {
        '^account set'          { return }
        '^account show'         { return 'mock-tenant' }
        '^acr show'             { return '{"adminUserEnabled":false,"publicNetworkAccess":"Disabled","privateEndpointConnections":[{"privateLinkServiceConnectionState":{"status":"Approved"}}]}' }
        '^security pricing show' { return 'Free' }
        '^policy assignment list' { return (('t114-no-privileged', 't114-volume-types', 't114-allowed-images' | ForEach-Object { "{`"name`":`"$_`",`"parameters`":{`"effect`":{`"value`":`"$effect`"}}}" }) -join ',' | ForEach-Object { "[$_]" }) }
        '^aks command invoke'   {
            if ($line -match 'get deploy') { return '{"exitCode":0,"logs":"1"}' }
            if ($line -match 'probe\.sh') { return '{"exitCode":1,"logs":"timed out"}' }
            if ($global:MockBroken) { return '{"exitCode":0,"logs":"pod/x created (server dry run)"}' }
            return '{"exitCode":1,"logs":"admission webhook \"validation.gatekeeper.sh\" denied the request"}'
        }
        '^aks show'             { return '{"apiServerAccessProfile":{"enablePrivateCluster":true},"aadProfile":{"managed":true},"disableLocalAccounts":true,"securityProfile":{"workloadIdentity":{"enabled":true}},"networkProfile":{"networkPolicy":"cilium"}}' }
        '^storage account show' { return '{"allowSharedKeyAccess":false}' }
        '^resource show.*containerApps' { return '{"properties":{"configuration":{"ingress":{"external":false},"registries":[{"identity":"id"}]}}}' }
        '^functionapp show'     { return '{"id":"/x","name":"func-x"}' }
        '^rest '                { return '{"properties":{"globalValidation":{"requireAuthentication":true,"unauthenticatedClientAction":"Return401"}}}' }
        '^functionapp config show' { return '{"ipSecurityRestrictionsDefaultAction":"Deny"}' }
        '^resource show'        { return '{"identity":{"type":"SystemAssigned"},"properties":{"accessControl":{"triggers":{"allowedCallerIpAddresses":[{}]}}}}' }
        '^deployment|^group|^ad |^provider|^acr ' { return }
        default { $global:LASTEXITCODE = 1; Write-Host "MOCK: unhandled az $line" }
    }
}
try {
    Write-Host '=== verify ==='; & (Join-Path $lab 'scripts/verify.ps1'); Write-Host "verify exit: $LASTEXITCODE"
    Write-Host '=== attack ==='; & (Join-Path $lab 'scripts/attack.ps1')
    Write-Host '=== deploy -WhatIf ==='; & (Join-Path $lab 'scripts/deploy.ps1') -WhatIf
}
finally { Remove-Item $local, $state -Recurse -Force; Remove-Item function:global:az, function:global:Invoke-WebRequest }
