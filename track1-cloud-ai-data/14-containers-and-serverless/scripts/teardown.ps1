<#
.SYNOPSIS
    T1·14 · deletes everything the lab made, and puts Defender for Containers back as it was.
#>
[CmdletBinding(SupportsShouldProcess)]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg
if ($PSCmdlet.ShouldProcess($cfg.ResourceGroup, 'delete the resource group')) {
    Invoke-Az group delete -n $cfg.ResourceGroup --yes | Out-Null
}
$f = Join-Path $script:StateDir 'defender-before.txt'
if ((Test-Path $f) -and $PSCmdlet.ShouldProcess('Defender for Containers', 'restore the old tier')) {
    $was = (Get-Content $f -Raw).Trim()
    Invoke-Az security pricing create -n Containers --tier $(if ($was -eq 'Standard') { 'standard' } else { 'free' }) | Out-Null
    Remove-Item $f
}
foreach ($pair in @(@('app', $cfg.AppName), @('group', $cfg.AdminGroupName))) {
    $id = Invoke-Az ad $pair[0] list --filter "displayName eq '$($pair[1])'" --query '[0].id' -o tsv
    if ($id -and $PSCmdlet.ShouldProcess($pair[1], 'delete')) {
        if ($pair[0] -eq 'app') { Invoke-Az ad app delete --id $id | Out-Null } else { Invoke-Az ad group delete -g $id | Out-Null }
    }
}
Remove-Item (Join-Path $script:StateDir 'outputs.json') -ErrorAction SilentlyContinue
Write-Host "Resource group exists: $(Invoke-Az group exists -n $cfg.ResourceGroup)"
Write-Host "Defender for Containers tier: $(Invoke-Az security pricing show -n Containers --query pricingTier -o tsv)"
