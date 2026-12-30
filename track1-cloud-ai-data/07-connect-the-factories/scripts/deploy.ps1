<#
.SYNOPSIS
    T1·07 · Deploys Steps 1 to 5 of guide/click-through.md. Step 6 is private-access.ps1.

.DESCRIPTION
    COST: about $0.56 an hour while it exists. The two gateways take 30 to 45 minutes to create.
    The tunnel's shared key is random, made for this run, passed to Azure and then deleted from disk.
    Needs: Azure CLI with Bicep, ssh-keygen. Owner of the TEST subscription.

.EXAMPLE
    .\deploy.ps1 -WhatIf
    .\deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Invoke-Az account set --subscription $cfg.SubscriptionId | Out-Null

# A key pair nobody keeps: the VM is only reached through Run Command.
$key = Join-Path $script:StateDir 'line-key'
if (-not (Test-Path "$key.pub")) {
    cmd /c "ssh-keygen -q -t rsa -b 3072 -N `"`" -C t107 -f `"$key`""
    if ($LASTEXITCODE -ne 0) { throw 'ssh-keygen failed.' }
    Remove-Item -LiteralPath $key -WhatIf:$false
}

$params = @{
    resilient         = @{ value = [bool] $cfg.Resilient }
    enableConnectorVm = @{ value = [bool] $cfg.EnablePrivateAccess }
    sshPublicKey      = @{ value = (Get-Content -LiteralPath "$key.pub" -Raw).Trim() }
    sharedKey         = @{ value = New-RandomSecret }
    connectorPassword = @{ value = New-RandomSecret }
}
$file = Join-Path $script:StateDir 'main.parameters.json'

try {
    @{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = $params } |
        ConvertTo-Json -Depth 8 | Set-Content -Path $file -Encoding UTF8 -WhatIf:$false
    $template = Join-Path $script:LabRoot 'bicep\main.bicep'

    if ($WhatIfPreference) {
        if ((az group exists --name $cfg.ResourceGroup) -ne 'true') { Write-Host "What if: resource group $($cfg.ResourceGroup) doesn't exist yet, so Azure can't preview the template."; return }
        Invoke-Az deployment group what-if --resource-group $cfg.ResourceGroup --template-file $template --parameters "@$file"
        return
    }

    Write-Step 1 'Two networks, two gateways, the tunnels, private storage and the inspection line'
    Invoke-Az group create --name $cfg.ResourceGroup --location $cfg.Location | Out-Null
    # The break-it removes the second tunnel. An incremental deployment never deletes, so do it here.
    $switched = $false
    if ((az group exists --name $cfg.ResourceGroup) -eq 'true') {
        $have = @(Get-AzJson network vpn-connection list --resource-group $cfg.ResourceGroup)
        $switched = $have.Count -gt 0 -and (($have.name -contains 'cn-t107-plant-to-cloud1') -ne [bool] $cfg.Resilient)
        if (-not $cfg.Resilient -and $have.name -contains 'cn-t107-plant-to-cloud1') {
            Invoke-Az network vpn-connection delete --resource-group $cfg.ResourceGroup --name cn-t107-plant-to-cloud1 | Out-Null
            Invoke-Az network local-gateway delete --resource-group $cfg.ResourceGroup --name lng-t107-cloud1 | Out-Null
        }
    }
    Invoke-Az deployment group create --resource-group $cfg.ResourceGroup --name t107-main --template-file $template --parameters "@$file" --query 'properties.outputs' --output json

    # Seen live 2026-12-30: after switching a running link between BGP and typed routes, it says Connected but carries
    # nothing until each connection is reset.
    if ($switched) {
        foreach ($c in @(Get-AzJson network vpn-connection list --resource-group $cfg.ResourceGroup)) {
            Invoke-Az resource invoke-action --action resetconnection --resource-group $cfg.ResourceGroup --resource-type Microsoft.Network/connections --name $c.name --api-version 2024-05-01 | Out-Null
        }
        Write-Host '  Connections reset after the routing change. Allow about 5 minutes.'
    }
}
finally {
    if (Test-Path $file) { Remove-Item -LiteralPath $file -WhatIf:$false }
}

Write-Host "`nDone. Give the tunnels a few minutes, then: .\verify.ps1"
if ($cfg.EnablePrivateAccess) { Write-Host 'Then Step 6: guide, install the connector, and .\private-access.ps1' }
