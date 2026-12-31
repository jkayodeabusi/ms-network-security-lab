<#
.SYNOPSIS
    T1·09 · Reads the deployment back and prints PASS / FAIL / MANUAL per step. Exits 1 if anything FAILs.
    Works whichever path you took: deploy.ps1 or the click-through guide.
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$rg = $cfg.ResourceGroup
$names = Get-LabNames -Config $cfg
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result { param([int] $Step, [string] $Check, [string] $Status, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }
function Test-Rule { param([int] $Step, [string] $Check, $Ok, [string] $Detail = '') Add-Result $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

$st = Invoke-AzJson storage account show --resource-group $rg --name $names.Storage
Test-Rule 1 'Storage: public network access is off' ($st.publicNetworkAccess -eq 'Disabled') $st.publicNetworkAccess
Test-Rule 1 'Storage: no anonymous reads, no shared keys' ($st.allowBlobPublicAccess -eq $false -and $st.allowSharedKeyAccess -eq $false)
$sql = Invoke-AzJson sql server show --resource-group $rg --name $names.Sql
Test-Rule 1 'SQL: public network access is off' ($sql.publicNetworkAccess -eq 'Disabled')
$kv = Invoke-AzJson keyvault show --resource-group $rg --name $names.Vault
Test-Rule 1 'Key Vault: public network access is off' ($kv.properties.publicNetworkAccess -eq 'Disabled')

foreach ($p in 'blob', 'sql', 'vault') {
    $pe = Invoke-AzJson network private-endpoint show --resource-group $rg --name "pe-$p"
    Test-Rule 2 "Private endpoint pe-$p is approved" ($pe.privateLinkServiceConnections[0].privateLinkServiceConnectionState.status -eq 'Approved')
}
foreach ($z in 'privatelink.blob.core.windows.net', 'privatelink.database.windows.net', 'privatelink.vaultcore.azure.net') {
    $links = @(Invoke-AzJson network private-dns link vnet list --resource-group $rg --zone-name $z)
    Test-Rule 3 "$z is linked to the company network" (@($links | Where-Object { $_.virtualNetwork.id -like '*/vnet-t109-company' }).Count -eq 1)
}

$probe = Get-ProbeResult -Config $cfg -Names $names
foreach ($h in $names.BlobHost, $names.SqlHost, $names.VaultHost) { Test-Rule 3 "$h resolves private inside the network" (Test-PrivateIp $probe.Dns[$h]) $probe.Dns[$h] }
Test-Rule 3 'The company can still read its records' ($probe.Blob -eq '200') "HTTP $($probe.Blob)"
Test-Rule 3 'SQL answers on 1433' ($probe.SqlPort -eq 'open')
Test-Rule 4 "Someone else's storage account is refused from the company subnet" ($probe.Other -eq '403') "HTTP $($probe.Other)"

$pls = Invoke-AzJson network private-link-service show --resource-group $rg --name pls-t109-score
Test-Rule 5 'Private Link service approves nobody automatically' (@($pls.autoApproval.subscriptions | Where-Object { $_ }).Count -eq 0)
Test-Rule 5 'The hospital connection is approved' (@($pls.privateEndpointConnections | Where-Object { $_.privateLinkServiceConnectionState.status -eq 'Approved' }).Count -eq 1)
$ip = Get-HospitalEndpointIp -Config $cfg
$answer = Invoke-OnVm -Config $cfg -Vm 'vm-t109-hospital' -Script "curl -s -m 15 http://$ip/"
Test-Rule 5 "The hospital gets a score from $ip" ($answer -match '"scoring-api"')

$sub = Invoke-AzJson account show --query id
foreach ($i in 0, 1) {
    $a = Invoke-AzJson rest --method get --url "https://management.azure.com/subscriptions/$sub/resourceGroups/$rg/providers/Microsoft.Network/networkSecurityPerimeters/nsp-t109/resourceAssociations/assoc-$($i)?api-version=2023-08-01-preview"
    Test-Rule 6 "Perimeter: $(@('Storage', 'Key Vault')[$i]) is associated, Enforced" ($a.properties.accessMode -eq 'Enforced')
}

if (-not $cfg.EnableSearch) { Add-Result 7 'AI Search over a shared private link' 'MANUAL' 'EnableSearch is off' }
else {
    $spl = Invoke-AzJson search shared-private-link-resource show --resource-group $rg --service-name $names.Search --name spl-records
    Test-Rule 7 'The search shared private link is approved' ($spl.properties.status -eq 'Approved') $spl.properties.status
    $token = Invoke-AzJson account get-access-token --resource https://search.azure.com --query accessToken
    $s = Invoke-RestMethod -Uri "https://$($names.Search).search.windows.net/indexers/ix-records/status?api-version=2024-07-01" -Headers @{ Authorization = "Bearer $token" }
    Test-Rule 7 'The indexer read the records' ($s.lastResult.status -eq 'success' -and $s.lastResult.itemsProcessed -ge 1) "$($s.lastResult.status), $($s.lastResult.itemsProcessed) document(s)"
}

if (-not $cfg.EnableResolver) { Add-Result 8 'On-premises name resolution' 'MANUAL' 'EnableResolver is off' }
else {
    $in = Invoke-AzJson rest --method get --url "https://management.azure.com/subscriptions/$sub/resourceGroups/$rg/providers/Microsoft.Network/dnsResolvers/dnspr-t109/inboundEndpoints/in?api-version=2022-07-01" --query 'properties.ipConfigurations[0].privateIpAddress'
    $a = Invoke-OnVm -Config $cfg -Vm 'vm-t109-probe' -Script "nslookup $($names.BlobHost) $in"
    Test-Rule 8 "The resolver at $in gives the private address" ($a -match 'Address:\s*10\.20\.2\.')
}

$code = Get-PublicStatus -Url "https://$($names.BlobHost)/$script:SampleBlob"
Test-Rule 9 'From outside, the records are refused' ($code -ge 400) "HTTP $code"

$results | Format-Table Step, Status, Check, Detail -Wrap | Out-String -Width 160 | Write-Host
$fail = @($results | Where-Object Status -eq 'FAIL').Count
Write-Host "$(@($results | Where-Object Status -eq 'PASS').Count) PASS · $fail FAIL · $(@($results | Where-Object Status -eq 'MANUAL').Count) MANUAL"
if ($fail) { exit 1 }
