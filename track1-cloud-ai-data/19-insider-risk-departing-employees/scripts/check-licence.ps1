<#
.SYNOPSIS
    T1·19 · Read-only. Which plans does this tenant have, how many seats are free, and do they include what this lab needs?
.DESCRIPTION
    Graph scope: Organization.Read.All
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -Scopes 'Organization.Read.All'
foreach ($s in Get-GraphAll -Path 'v1.0/subscribedSkus') {
    Write-Host "$($s.skuPartNumber): $($s.consumedUnits) of $($s.prepaidUnits.enabled) seats used, $($s.capabilityStatus)"
    $s.servicePlans | Where-Object { $_.servicePlanName -match 'INSIDER|EQUIVIO|AUDIT|COMMUNICATIONS_DLP|DLP|MTP|WINDEFATP|INFORMATION_PROTECTION|AAD_PREMIUM|COPILOT' } |
        Sort-Object servicePlanName | ForEach-Object { Write-Host "    $($_.servicePlanName): $($_.provisioningStatus)" }
}
