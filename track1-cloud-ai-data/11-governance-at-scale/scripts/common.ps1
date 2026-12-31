# Shared by the T1·11 scripts. Needs: Azure CLI signed in; Owner on a test subscription;
# permission to create management groups (on by default for every user in a tenant).
$ErrorActionPreference = 'Continue'
$Here = Split-Path $PSScriptRoot -Parent
$Cfg = Import-PowerShellDataFile "$PSScriptRoot\config.psd1"
$State = "$Here\state"
New-Item -ItemType Directory -Force $State | Out-Null
$Sub = az account show --query id -o tsv
if (-not $Sub) { throw 'Run az login first.' }
$Top = "/providers/Microsoft.Management/managementGroups/$($Cfg.TopGroup)"
$RgId = "/subscriptions/$Sub/resourceGroups/$($Cfg.ResourceGroup)"

function Assert-Ok($what) { if ($LASTEXITCODE -ne 0) { throw "$what failed." } }
function Write-JsonParam($name, $values) {
    $p = @{}; foreach ($k in $values.Keys) { $p[$k] = @{ value = $values[$k] } }
    $path = "$State\$name.parameters.json"
    @{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'
       contentVersion = '1.0.0.0'; parameters = $p } | ConvertTo-Json -Depth 8 | Set-Content $path -Encoding utf8
    "@$path"
}
function Get-LabName($type) {
    az resource list -g $Cfg.ResourceGroup --resource-type $type --query "[?starts_with(name,'t111')].name | [0]" -o tsv
}
