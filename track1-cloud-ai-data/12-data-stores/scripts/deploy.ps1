<# Step 1 to 10 · deploy the Bicep. Needs: az login, Owner on the test subscription.
   -WhatIf shows the changes and deploys nothing. #>
[CmdletBinding()]
param([switch]$WhatIf)
. "$PSScriptRoot\common.ps1"

$me = Invoke-Az ad signed-in-user show --query id -o tsv
$ip = (Invoke-RestMethod 'https://api.ipify.org')   # sends nothing but the request
$params = @(
    "operatorObjectId=$me", "operatorIp=$ip",
    "enable_defender_storage=$($Config.EnableDefenderStorage.ToString().ToLower())",
    "enable_defender_sql=$($Config.EnableDefenderSql.ToString().ToLower())",
    "malwareCapGb=$($Config.MalwareCapGb)", "sqlLocation=$($Config.SqlLocation)"
)
# A new suffix per rebuild: a deleted vault keeps its name for 7 days (purge protection).
$suffixFile = Join-Path $StateDir 'suffix.txt'
if (-not (Test-Path $suffixFile)) { -join ((97..122) | Get-Random -Count 6 | ForEach-Object { [char]$_ }) | Set-Content $suffixFile }
$params += "suffix=$(Get-Content $suffixFile -TotalCount 1)"
$template = Join-Path $PSScriptRoot '..\bicep\main.bicep'

foreach ($ns in 'Microsoft.Storage','Microsoft.Sql','Microsoft.KeyVault','Microsoft.Security','Microsoft.EventGrid','Microsoft.OperationalInsights','Microsoft.ManagedIdentity') {
    if (-not $WhatIf) { Invoke-Az provider register -n $ns --wait }
}
Invoke-Az group create -n $Config.ResourceGroup -l $Config.Location -o none
if ($WhatIf) {
    Invoke-Az deployment group what-if -g $Config.ResourceGroup -f $template -p @params
    return
}
$out = Invoke-Az deployment group create -g $Config.ResourceGroup -n t112 -f $template -p @params --query properties.outputs -o json | ConvertFrom-Json
[ordered]@{
    storageAccount = $out.storageAccount.value; keyVault = $out.keyVault.value
    sqlServer = $out.sqlServer.value; workspace = $out.workspace.value
} | ConvertTo-Json | Set-Content (Join-Path $StateDir 'outputs.json') -Encoding utf8

if ($Config.EnableDefenderKeyVault) {
    # Keep the first value: a second deploy must not record our own 'Standard' as "before".
    $beforeFile = Join-Path $StateDir 'kv-plan-before.txt'
    if (-not (Test-Path $beforeFile)) { Invoke-Az security pricing show -n KeyVaults --query pricingTier -o tsv | Set-Content $beforeFile }
    Invoke-Az security pricing create -n KeyVaults --tier Standard -o none
}
Write-Host 'Deployed. Next: upload.ps1, promote.ps1, verify.ps1'
