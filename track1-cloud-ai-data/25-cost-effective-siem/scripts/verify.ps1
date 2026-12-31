<# Reads the settings and the data back. PASS or FAIL per step. #>
[CmdletBinding()]
param([switch]$SkipData)
. "$PSScriptRoot\common.ps1"
$rg = $Config.ResourceGroup
$script:fail = 0
function Check([string]$Step, [bool]$Ok) {
    if ($Ok) { "PASS  $Step" } else { $script:fail++; "FAIL  $Step" }
}
function Get-Arm([string]$Url) { Invoke-Az rest --method get --url $Url -o json | ConvertFrom-Json }

$law = Invoke-Az monitor log-analytics workspace show -g $rg -n $Config.Workspace -o json | ConvertFrom-Json
Check '1  Daily cap set' ($law.workspaceCapping.dailyQuotaGb -eq $Config.DailyCapGb)
$base = "https://management.azure.com$($law.id)/providers/Microsoft.SecurityInsights"
Check '1  Sentinel enabled' (@((Get-Arm "$base/onboardingStates?api-version=2024-03-01").value).Count -ge 1)
Check '2  Content hub solution installed (portal step)' (@((Get-Arm "$base/contentPackages?api-version=2024-03-01").value |
        Where-Object { $_.properties.displayName -eq 'Common Event Format' }).Count -ge 1)
$dcr = Get-Arm "https://management.azure.com$($law.id -replace '/providers/Microsoft.OperationalInsights/.*', '')/providers/Microsoft.Insights/dataCollectionRules/dcr-t125-linux?api-version=2023-03-11"
Check '3  Severity 7+ split to FirewallAlerts_CL' (@($dcr.properties.dataFlows | Where-Object { $_.outputStream -eq 'Custom-FirewallAlerts_CL' }).Count -eq 1)

$fw = (Get-Arm (Get-TableUrl 'CommonSecurityLog')).properties
Check '7  Firewall logs in the data lake tier' ($fw.plan -eq 'Auxiliary')
Check '7  Firewall logs kept two years' ($fw.totalRetentionInDays -ge $Config.RetentionDays)
$al = (Get-Arm (Get-TableUrl 'FirewallAlerts_CL')).properties
Check '7  Alert slice stays in analytics' ($al.plan -eq 'Analytics')

Check '8  Analytics rule enabled' (@((Get-Arm "$base/alertRules?api-version=2024-03-01").value |
        Where-Object { $_.properties.displayName -like 'T1-25*' -and $_.properties.enabled }).Count -eq 1)
$cap = Invoke-Az resource list -g $rg --resource-type Microsoft.Insights/scheduledQueryRules --query "[?name=='alert-t125-daily-cap'] | length(@)" -o tsv
Check '8  Cap-reached alert exists' ([int]$cap -eq 1)

if (-not $SkipData) {
    # Analytics tables only. CommonSecurityLog in the lake is queried in Data lake exploration.
    foreach ($t in 'Syslog', 'FirewallAlerts_CL', 'DeviceGateway_CL') {
        Check "9  $t has rows" ((Get-RowCount $law.customerId $t) -gt 0)
    }
}
"$script:fail FAIL"
if ($script:fail) { exit 1 }
