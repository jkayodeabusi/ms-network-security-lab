<#
.SYNOPSIS
    T1·09 · Step 7 · AI Search indexes the records over a shared private link. Approves the link on the storage
    account (a person's yes), then builds the data source, index and indexer, pinned to the private environment.
#>
[CmdletBinding(SupportsShouldProcess)]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (-not $cfg.EnableSearch) { Write-Host 'EnableSearch is off: nothing to do.'; return }
$names = Get-LabNames -Config $cfg
$storageId = Invoke-AzJson storage account show --resource-group $cfg.ResourceGroup --name $names.Storage --query id

$pending = @(Invoke-AzJson network private-endpoint-connection list --id $storageId) | Where-Object {
    $_.properties.privateLinkServiceConnectionState.status -eq 'Pending' -and $_.properties.privateLinkServiceConnectionState.description -like '*T1-09 search indexer*' }
foreach ($c in $pending) {
    if ($PSCmdlet.ShouldProcess($c.name, 'approve the search service private connection')) {
        az network private-endpoint-connection approve --id $c.id --description 'Approved by a person' --only-show-errors --output none
    }
}
if ($WhatIfPreference) { return }

$token = Invoke-AzJson account get-access-token --resource https://search.azure.com --query accessToken
$base = "https://$($names.Search).search.windows.net"
function Send-Search { param($Method, $Path, $Body)
    $a = @{ Method = $Method; Uri = "$base/$($Path)?api-version=2024-07-01"; Headers = @{ Authorization = "Bearer $token" } }
    if ($Body) { $a.Body = ($Body | ConvertTo-Json -Depth 8); $a.ContentType = 'application/json' }
    Invoke-RestMethod @a }

Send-Search PUT 'datasources/ds-records' @{ name = 'ds-records'; type = 'azureblob'; credentials = @{ connectionString = "ResourceId=$storageId;" }; container = @{ name = 'records' } } | Out-Null
Send-Search PUT 'indexes/records' @{ name = 'records'; fields = @(
    @{ name = 'id'; type = 'Edm.String'; key = $true }, @{ name = 'content'; type = 'Edm.String'; searchable = $true }) } | Out-Null
Send-Search PUT 'indexers/ix-records' @{ name = 'ix-records'; dataSourceName = 'ds-records'; targetIndexName = 'records'
    parameters = @{ configuration = @{ executionEnvironment = 'private' } }
    fieldMappings = @(@{ sourceFieldName = 'metadata_storage_path'; targetFieldName = 'id'; mappingFunction = @{ name = 'base64Encode' } }) } | Out-Null
foreach ($i in 1..20) {
    Start-Sleep -Seconds 15
    $s = Send-Search GET 'indexers/ix-records/status'
    if ($s.lastResult.status -in 'success', 'transientFailure', 'persistentFailure') { break }
}
Write-Host "Indexer: $($s.lastResult.status) · documents: $($s.lastResult.itemsProcessed) · failed: $($s.lastResult.itemsFailed)"
if ($s.lastResult.errorMessage) { Write-Host $s.lastResult.errorMessage }
