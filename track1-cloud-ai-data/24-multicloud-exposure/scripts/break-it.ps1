# T1-24 - stops watching the web server's AWS account, so the path has no first half.
# Saves that connector, deletes it, and -Restore puts it back. The other account stays connected.
[CmdletBinding(SupportsShouldProcess)] param([switch] $Restore)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg
$file = Join-Path $script:StateDir 'connector-web.json'
if ($Restore) {
    if (-not (Test-Path $file)) { throw "Nothing to restore: $file is missing." }
    $saved = Get-Content $file -Raw | ConvertFrom-Json
    $put = Join-Path $script:StateDir 'connector-put.json'
    $saved | Select-Object location, tags, properties | ConvertTo-Json -Depth 20 | Set-Content $put -Encoding ascii -WhatIf:$false
    if ($PSCmdlet.ShouldProcess($saved.name, 'recreate the AWS connector')) {
        Invoke-Az @('rest', '--method', 'put', '--url', "https://management.azure.com$($saved.id)?api-version=$script:ConnectorApi", '--body', "@$put") | Out-Null
        'Restored. Run verify.ps1. The path returns after the next scans (allow up to 24 h).'
    }
    return
}
$id = Get-AwsAccountId $cfg $cfg.AwsWebProfile
$c = @(Get-AwsConnectors $cfg | Where-Object { $_.properties.hierarchyIdentifier -eq $id })
if ($c.Count -ne 1) { throw 'No connector for the web AWS account. Connect it first.' }
$c[0] | ConvertTo-Json -Depth 20 | Set-Content $file -Encoding utf8 -WhatIf:$false
if ($PSCmdlet.ShouldProcess($c[0].name, "delete the web account's connector")) {
    Invoke-Az @('rest', '--method', 'delete', '--url', "https://management.azure.com$($c[0].id)?api-version=$script:ConnectorApi") | Out-Null
    'Broken. The other account still shows as healthy. Run attack.ps1: the key still works.'
}
