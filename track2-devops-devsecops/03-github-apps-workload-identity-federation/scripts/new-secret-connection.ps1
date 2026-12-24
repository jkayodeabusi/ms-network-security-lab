<#
.SYNOPSIS
    T2·03 Step 8 · the "before": one Azure service connection that signs in with a client secret, made by Azure DevOps itself.
.DESCRIPTION
    Only for the lab, so there is something to convert. Azure DevOps creates an app registration with a secret and gives it
    Contributor on ONE empty resource group. The secret never reaches this script. Free. Needs: Azure CLI signed in to the
    tenant of the Azure DevOps organization, as Owner of the subscription. To remove it: Service connections >
    the connection > Delete. That also deletes the app registration Azure DevOps made. Then delete the resource group.
.EXAMPLE
    ./new-secret-connection.ps1 -Organization https://dev.azure.com/<org> -Project <project> -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [string] $Organization, [Parameter(Mandatory)] [string] $Project,
      [string] $Name = 'larkfield-prod-reader', [string] $ResourceGroup = 'rg-t203-larkfield', [string] $Location = 'eastus2')

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$ado = '499b84ac-1321-427f-aa17-267ca6975798'
$org = $Organization.TrimEnd('/')
$sub = (Invoke-Native { & az account show -o json } | Out-String) | ConvertFrom-Json
$proj = (Invoke-Native { & az rest --resource $ado -m GET -u "$org/_apis/projects/$([uri]::EscapeDataString($Project))?api-version=7.1" -o json } | Out-String) | ConvertFrom-Json
if (-not $proj.id) { throw "Can't read the project '$Project'." }
if (-not $PSCmdlet.ShouldProcess("$Name -> $ResourceGroup", 'create a service connection with a client secret')) { return }

$null = Invoke-Native { & az group create -n $ResourceGroup -l $Location --tags lab=ms-security-lab-t203 -o none }
$body = @{
    name = $Name; type = 'azurerm'; url = 'https://management.azure.com/'
    description = 'T2·03 lab: the old way, a client secret'
    data = @{ subscriptionId = $sub.id; subscriptionName = $sub.name; environment = 'AzureCloud'; scopeLevel = 'Subscription'; creationMode = 'Automatic' }
    authorization = @{ scheme = 'ServicePrincipal'; parameters = @{ tenantid = $sub.tenantId; authenticationType = 'spnKey'; serviceprincipalid = ''; serviceprincipalkey = ''
                       scope = "/subscriptions/$($sub.id)/resourcegroups/$ResourceGroup" } }
    isShared = $false
    serviceEndpointProjectReferences = @(@{ projectReference = @{ id = $proj.id; name = $proj.name }; name = $Name })
}
$tmp = [IO.Path]::GetTempFileName()
try {
    [IO.File]::WriteAllText($tmp, ($body | ConvertTo-Json -Depth 10))
    $o = Invoke-Native { & az rest --resource $ado -m POST -u "$org/_apis/serviceendpoint/endpoints?api-version=7.1" --headers 'content-type=application/json' -b "@$tmp" -o json } | Out-String
    if ($LASTEXITCODE -ne 0) { throw "Could not create it: $o" }
} finally { Remove-Item $tmp -Force }
$id = ($o | ConvertFrom-Json).id
foreach ($i in 1..20) {
    $e = (Invoke-Native { & az rest --resource $ado -m GET -u "$org/$([uri]::EscapeDataString($Project))/_apis/serviceendpoint/endpoints/${id}?api-version=7.1" -o json } | Out-String) | ConvertFrom-Json
    if ($e.isReady) { Write-Ok "$Name is ready. It signs in with a SECRET, on $ResourceGroup only."; return }
    if ($e.operationStatus.state -eq 'Failed') { throw "Azure DevOps could not create it: $($e.operationStatus.statusMessage)" }
    Start-Sleep 5
}
throw "$Name isn't ready after 100 seconds. Look at Project settings > Service connections."
