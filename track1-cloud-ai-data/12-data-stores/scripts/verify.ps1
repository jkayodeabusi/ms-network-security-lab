<# Reads the settings back. PASS/FAIL per step. SKIP = a paid flag is off. #>
[CmdletBinding()]
param()
. "$PSScriptRoot\common.ps1"
$rg = $Config.ResourceGroup
$o = Get-LabOutputs
$script:fail = 0
function Check([string]$Step, [bool]$Ok) {
    if ($Ok) { "PASS  $Step" } else { $script:fail++; "FAIL  $Step" }
}

$st = Invoke-Az storage account show -g $rg -n $o.storageAccount -o json | ConvertFrom-Json
Check '1  Shared Key off' ($st.allowSharedKeyAccess -eq $false)
Check '1  Public blob access off' ($st.allowBlobPublicAccess -eq $false)
Check '1  Storage firewall default Deny' ($st.networkRuleSet.defaultAction -eq 'Deny')
Check '2  Gate requires a clean scan' ($Config.RequireCleanScan -eq $true)
$pol = Invoke-Az storage container immutability-policy show -g $rg --account-name $o.storageAccount -c invoices -o json | ConvertFrom-Json
Check '3  Invoices immutable' ($pol.immutabilityPeriodSinceCreationInDays -ge 1)

if ($Config.EnableDefenderStorage) {
    $id = "$($st.id)/providers/Microsoft.Security/defenderForStorageSettings/current"
    $d = (Invoke-Az rest --method get --url "https://management.azure.com$($id)?api-version=2025-06-01" -o json | ConvertFrom-Json).properties
    Check '5  Malware scanning on upload' ($d.malwareScanning.onUpload.isEnabled -eq $true)
    Check '5  Scan cap set' ($d.malwareScanning.onUpload.capGBPerMonth -eq $Config.MalwareCapGb)
} else { 'SKIP  5  Defender for Storage (flag off)' }

$kv = (Invoke-Az keyvault show -g $rg -n $o.keyVault -o json | ConvertFrom-Json).properties
Check '6  Vault uses RBAC' ($kv.enableRbacAuthorization -eq $true)
Check '6  Vault purge protection' ($kv.enablePurgeProtection -eq $true)
Check '6  Vault firewall default Deny' ($kv.networkAcls.defaultAction -eq 'Deny')

$ad = Invoke-Az sql server ad-only-auth get -g $rg -n $o.sqlServer -o json | ConvertFrom-Json
Check '7  SQL Entra-only' ($ad.azureAdOnlyAuthentication -eq $true)
$tde = Invoke-Az sql server tde-key show -g $rg -s $o.sqlServer -o json | ConvertFrom-Json
Check '8  TDE protector is our key' ($tde.serverKeyType -eq 'AzureKeyVault')
$audit = Invoke-Az sql server audit-policy show -g $rg -n $o.sqlServer -o json | ConvertFrom-Json
Check '9  Auditing to Azure Monitor' ($audit.state -eq 'Enabled' -and $audit.isAzureMonitorTargetEnabled)

if ($Config.EnableDefenderSql) {
    $t = Invoke-Az sql server advanced-threat-protection-setting show -g $rg -n $o.sqlServer -o json | ConvertFrom-Json
    Check '10 Defender for SQL on' ($t.state -eq 'Enabled')
} else { 'SKIP  10 Defender for SQL (flag off)' }
if ($Config.EnableDefenderKeyVault) {
    Check '11 Defender for Key Vault on' ((Invoke-Az security pricing show -n KeyVaults --query pricingTier -o tsv) -eq 'Standard')
} else { 'SKIP  11 Defender for Key Vault (flag off)' }

"$script:fail FAIL"
if ($script:fail) { exit 1 }
