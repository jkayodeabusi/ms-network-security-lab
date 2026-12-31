<#
.SYNOPSIS
    T1·14 · reads the lab back and prints PASS / FAIL / WARN / MANUAL per step. Exits 1 if anything FAILs.
.DESCRIPTION
    The checks are fixed rules: they don't read PolicyEffect, so the break-it can't hide from them.
#>
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg
$o = Get-LabOutputs
$g = $cfg.ResourceGroup
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result([int] $Step, [string] $Status, [string] $Check, [string] $Detail = '') { $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }
function Test-Rule([int] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $Step $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Check $Detail }
function Get-Json { Invoke-Az @args -o json | Out-String | ConvertFrom-Json }

$acr = Get-Json acr show -n $o.registryName
Test-Rule 1 'Registry: no admin user' (-not $acr.adminUserEnabled)
Test-Rule 1 'Registry: no public network' ($acr.publicNetworkAccess -eq 'Disabled') $acr.publicNetworkAccess
Test-Rule 1 'Registry: private endpoint approved' (@($acr.privateEndpointConnections | Where-Object { $_.privateLinkServiceConnectionState.status -eq 'Approved' }).Count -ge 1)

$tier = Invoke-Az security pricing show -n Containers --query pricingTier -o tsv
if ($tier -eq 'Standard') { Add-Result 2 'PASS' 'Defender for Containers is on' } else { Add-Result 2 'WARN' 'Defender for Containers is off' 'no scanning, no runtime alerts' }
$sensor = (Get-Json aks show -g $g -n $o.clusterName).securityProfile.defender.securityMonitoring.enabled
if ($tier -eq 'Standard') { Test-Rule 2 'Defender sensor is on the cluster' $sensor }
Add-Result 2 'MANUAL' 'Gated deployment rule (Deny) and security gating' 'portal: guide Step 2'

$assign = Get-Json policy assignment list -g $g
foreach ($name in 't114-no-privileged', 't114-volume-types', 't114-allowed-images') {
    $a = $assign | Where-Object { $_.name -eq $name }
    Test-Rule 2 "Admission policy $name denies" ($a -and $a.parameters.effect.value -eq 'Deny') "$($a.parameters.effect.value)"
}
# What the cluster does, not what the settings say. Dry run: nothing is created.
foreach ($t in @(@{ f = 'bad-pod.yaml'; n = 'a privileged hostPath pod' }, @{ f = 'public-image-pod.yaml'; n = 'an image from a public registry' })) {
    $r = Invoke-Kube $cfg "kubectl apply -f $($t.f) --dry-run=server" (Expand-Manifest $t.f)
    Test-Rule 2 "The cluster refuses $($t.n)" ($r.Code -ne 0 -and $r.Log -match 'denied the request')
}

$aks = Get-Json aks show -g $g -n $o.clusterName
Test-Rule 3 'API server is private' $aks.apiServerAccessProfile.enablePrivateCluster
Test-Rule 3 'Entra sign-in, local accounts off' ($aks.aadProfile.managed -and $aks.disableLocalAccounts)
Test-Rule 3 'Workload identity on' $aks.securityProfile.workloadIdentity.enabled
Test-Rule 3 'Network policy on' ($aks.networkProfile.networkPolicy -eq 'cilium') $aks.networkProfile.networkPolicy
$r = Invoke-Kube $cfg 'kubectl get deploy model-server -n model -o jsonpath={.status.readyReplicas}'
Test-Rule 3 'Model server is running (so it read its weights with its own identity)' ($r.Log -eq '1') $r.Log
$sa = Get-Json storage account show -n $o.modelStorageName -g $g
Test-Rule 3 'Weights storage allows no account keys' (-not $sa.allowSharedKeyAccess)

if ($o.containerAppName) {
    $ca = Get-Json resource show -g $g -n $o.containerAppName --resource-type Microsoft.App/containerApps
    Test-Rule 4 'Front end: internal ingress only' (-not $ca.properties.configuration.ingress.external)
    Test-Rule 4 'Front end: pulls with a managed identity, no password' ($ca.properties.configuration.registries[0].identity -and -not $ca.properties.configuration.registries[0].passwordSecretRef)

    $site = Get-Json functionapp show -g $g -n $o.functionHost.Split('.')[0]
    $auth = Get-Json rest --method get --url "https://management.azure.com$($site.id)/config/authsettingsV2/list?api-version=2024-04-01"
    Test-Rule 5 'Webhook: sign-in required (401 without it)' ($auth.properties.globalValidation.requireAuthentication -and $auth.properties.globalValidation.unauthenticatedClientAction -eq 'Return401')
    $net = Get-Json functionapp config show -g $g -n $site.name
    Test-Rule 5 'Webhook: network denies by default' ($net.ipSecurityRestrictionsDefaultAction -eq 'Deny') $net.ipSecurityRestrictionsDefaultAction
    $code = try { (Invoke-WebRequest -Uri "https://$($o.functionHost)/" -UseBasicParsing -TimeoutSec 60).StatusCode } catch { [int]$_.Exception.Response.StatusCode }
    Test-Rule 5 'Webhook: an anonymous call is refused' ($code -in 401, 403) "HTTP $code"

    $la = Get-Json resource show -g $g -n $o.logicAppName --resource-type Microsoft.Logic/workflows
    Test-Rule 6 'Logic App has its own identity' ($la.identity.type -eq 'SystemAssigned')
    Test-Rule 6 'Logic App trigger is limited to the allowed range' (@($la.properties.accessControl.triggers.allowedCallerIpAddresses).Count -ge 1)
} else { Add-Result 4 'WARN' 'Serverless parts not deployed (EnableServerless is off)' }

$results | Sort-Object Step | Format-Table Step, Status, Check, Detail -AutoSize -Wrap | Out-String -Width 200 | Write-Host
$fail = @($results | Where-Object Status -eq 'FAIL').Count
Write-Host ("{0} PASS, {1} FAIL, {2} WARN, {3} MANUAL" -f @($results | Where-Object Status -eq 'PASS').Count, $fail, @($results | Where-Object Status -eq 'WARN').Count, @($results | Where-Object Status -eq 'MANUAL').Count)
if ($fail) { exit 1 }
