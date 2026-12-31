<# Deploys steps 1 to 8. Needs: az login and Owner on a TEST subscription.
   -WhatIf shows the changes and deploys nothing. #>
[CmdletBinding()]
param([switch]$WhatIf)
. "$PSScriptRoot\common.ps1"
$rg = $Config.ResourceGroup
$me = Invoke-Az ad signed-in-user show --query id -o tsv
# Random per deploy, never written down: nothing can reach the VMs from outside.
$bytes = New-Object byte[] 24
[Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$pw = 'Aa1!' + [Convert]::ToBase64String($bytes)
$params = @(
    "operatorObjectId=$me", "adminPassword=$pw", "vmSize=$($Config.VmSize)",
    "dailyCapGb=$($Config.DailyCapGb)", "enableWindowsVm=$($Config.EnableWindowsVm.ToString().ToLower())"
)
$template = Join-Path $PSScriptRoot '..\bicep\main.bicep'

if (-not $WhatIf) {
    foreach ($ns in 'Microsoft.OperationalInsights','Microsoft.OperationsManagement','Microsoft.SecurityInsights','Microsoft.Insights','Microsoft.Compute','Microsoft.Network') {
        Invoke-Az provider register -n $ns --wait
    }
}
Invoke-Az group create -n $rg -l $Config.Location -o none
if ($WhatIf) { Invoke-Az deployment group what-if -g $rg -f $template -p @params; return }

$out = Invoke-Az deployment group create -g $rg -n t125 -f $template -p @params --query properties.outputs -o json | ConvertFrom-Json
[ordered]@{
    workspace = $out.workspace.value; linuxVm = $out.linuxVm.value; windowsVm = $out.windowsVm.value
    customEndpoint = $out.customEndpoint.value; customDcr = $out.customDcrImmutableId.value
} | ConvertTo-Json | Set-Content (Join-Path $StateDir 'outputs.json') -Encoding utf8

# Step 5 · Microsoft data connector for Azure resources: the Activity log (free data).
$law = Invoke-Az monitor log-analytics workspace show -g $rg -n $Config.Workspace --query id -o tsv
Invoke-Az monitor diagnostic-settings subscription create -n t125-activity -l $Config.Location --workspace $law `
    --logs '[{\"category\":\"Administrative\",\"enabled\":true},{\"category\":\"Security\",\"enabled\":true},{\"category\":\"Policy\",\"enabled\":true}]' -o none
Write-Host 'Deployed. Next: connect the workspace to the Defender portal (guide step 2), then send-logs.ps1.'
