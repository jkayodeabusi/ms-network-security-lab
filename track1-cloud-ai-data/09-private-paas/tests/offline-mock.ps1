# T1·09 · Runs verify.ps1 against a pretend Azure, once healthy and once broken. Nothing is signed in or deployed.
# -Broken: the blob zone link is gone, so the name resolves to a public address.
param([switch] $Broken)
$work = Join-Path ([IO.Path]::GetTempPath()) "t109-mock-$PID"
New-Item -ItemType Directory -Force -Path (Join-Path $work 'scripts') | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\scripts\*.ps*1') (Join-Path $work 'scripts') -Exclude config.local.psd1
Set-Content (Join-Path $work 'scripts\config.local.psd1') "@{ SubscriptionId = 'pretend' }"
$global:Broken = [bool]$Broken

function global:az {
    $global:LASTEXITCODE = 0
    $c = $args -join ' '
    $j = { param($o) ConvertTo-Json $o -Depth 10 }
    if ($c -like 'account set*') { return }
    if ($c -like 'deployment group show*') { return & $j @{ storageName = @{value='stmock'}; otherStorageName = @{value='stother'}; sqlName = @{value='sqlmock'}; vaultName = @{value='kvmock'}; searchName = @{value=''} } }
    if ($c -like 'storage account show*') { return & $j @{ publicNetworkAccess='Disabled'; allowBlobPublicAccess=$false; allowSharedKeyAccess=$false } }
    if ($c -like 'sql server show*') { return & $j @{ publicNetworkAccess='Disabled' } }
    if ($c -like 'keyvault show*') { return & $j @{ properties=@{ publicNetworkAccess='Disabled' } } }
    if ($c -like 'network private-endpoint show*pe-hospital-score*') { return '"nic-id"' }
    if ($c -like 'network private-endpoint show*') { return & $j @{ privateLinkServiceConnections=@(@{ privateLinkServiceConnectionState=@{ status='Approved' } }) } }
    if ($c -like 'network private-dns link vnet list*') {
        if ($global:Broken -and $c -like '*blob*') { return '[]' }
        return '[{"virtualNetwork":{"id":"/x/virtualNetworks/vnet-t109-company"}}]' }
    if ($c -like 'vm run-command invoke*vm-t109-hospital*') { return & $j @{ value=@(@{ message='{"service":"scoring-api"}' }) } }
    if ($c -like 'vm run-command invoke*') {
        $blobIp = if ($global:Broken) { '20.0.0.9' } else { '10.20.2.4' }
        $blob = if ($global:Broken) { '403' } else { '200' }
        return & $j @{ value=@(@{ message="DNS stmock.blob.core.windows.net $blobIp`nDNS sqlmock.database.windows.net 10.20.2.5`nDNS kvmock.vault.azure.net 10.20.2.6`nBLOB $blob`nSQLPORT open`nOTHER 403`n" }) } }
    if ($c -like 'network private-link-service show*') { return & $j @{ autoApproval=@{ subscriptions=@() }; privateEndpointConnections=@(@{ privateLinkServiceConnectionState=@{ status='Approved' } }) } }
    if ($c -like 'network nic show*') { return '"10.20.1.5"' }
    if ($c -like 'account show*') { return '"pretend"' }
    if ($c -like 'rest --method get*') { return & $j @{ properties=@{ accessMode='Enforced' } } }
    $global:LASTEXITCODE = 1
}
function global:Invoke-WebRequest { [pscustomobject]@{ StatusCode = 409; Content = '' } }

& (Join-Path $work 'scripts\verify.ps1')
$code = $LASTEXITCODE
Remove-Item -Recurse -Force $work
exit $code
