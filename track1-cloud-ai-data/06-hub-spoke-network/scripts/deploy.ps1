<#
.SYNOPSIS
    T1·06 · Deploys the hub-and-spoke network, then commits the Virtual Network Manager configurations.
.EXAMPLE
    .\deploy.ps1 -WhatIf
    .\deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig

# One network manager per scope and access type: stop early if the subscription already has another one.
$other = @(Invoke-Az resource list --resource-type Microsoft.Network/networkManagers | Where-Object { $_.name -ne "vnm-$($cfg.Prefix)" })
if ($other) { Write-Warning "This subscription already has a network manager ($($other.name -join ', ')). Its rules may overlap this lab." }

$key = ''
if ($cfg.EnableVms) {
    $keyFile = Join-Path $script:StateDir 'labkey'
    if (-not (Test-Path "$keyFile.pub")) { ssh-keygen -q -t rsa -b 3072 -N '""' -f $keyFile }
    $key = (Get-Content "$keyFile.pub" -Raw).Trim()
}
$params = @{
    prefix = $cfg.Prefix; vmSize = $cfg.VmSize; sshPublicKey = $key; adminPortAccess = $cfg.AdminPortAccess
    enableFirewall = $cfg.EnableFirewall; enableNat = $cfg.EnableNat; enableResolver = $cfg.EnableResolver
    enableVms = $cfg.EnableVms; enableFlowLogs = $cfg.EnableFlowLogs; useHubGateway = $cfg.UseHubGateway
}
$file = Join-Path $script:StateDir 'main.parameters.local.json'
$doc = @{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = @{} }
foreach ($k in $params.Keys) { $doc.parameters[$k] = @{ value = $params[$k] } }
$doc | ConvertTo-Json -Depth 5 | Set-Content $file -Encoding ascii
$template = Join-Path $script:LabRoot 'bicep/main.bicep'

Write-Step 1 'The IP plan: hub 10.60.0.0/22, spokes 10.60.4.0/24 and 10.60.5.0/24, nothing on-premises uses'
if ($WhatIfPreference) {
    # Preview only. A resource group is needed for what-if; say so instead of creating one.
    if ((az group exists --name $cfg.ResourceGroup) -ne 'true') { Write-Host "  what-if needs the resource group $($cfg.ResourceGroup): az group create --name $($cfg.ResourceGroup) --location $($cfg.Location)"; return }
    az deployment group what-if --resource-group $cfg.ResourceGroup --template-file $template --parameters "@$file"
    return
}
if ($cfg.EnableFlowLogs) { az provider register --namespace Microsoft.Insights --wait --only-show-errors }
Invoke-Az group create --name $cfg.ResourceGroup --location $cfg.Location --tags lab=t1-06 | Out-Null
Write-Host '  deploying (with the firewall, allow about 15 minutes)...'
$d = Invoke-Az deployment group create --resource-group $cfg.ResourceGroup --name t106-main --template-file $template --parameters "@$file"
$out = $d.properties.outputs
$out | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $script:StateDir 'outputs.json') -Encoding UTF8

Write-Step 2 'Virtual Network Manager: commit the hub-and-spoke topology and the security admin rules'
Publish-AvnmConfig $cfg Connectivity $out.connectivityId.value
Publish-AvnmConfig $cfg SecurityAdmin $out.securityId.value
Write-Host "`nDone. Check it: .\verify.ps1"
