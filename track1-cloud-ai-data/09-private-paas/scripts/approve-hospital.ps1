# T1·09 · Step 5 · A person approves the hospital's connection. Nothing is auto-approved.
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$pls = Invoke-AzJson network private-link-service show --resource-group $cfg.ResourceGroup --name pls-t109-score
if (-not $pls) { throw 'No Private Link service. Run deploy.ps1.' }
foreach ($c in $pls.privateEndpointConnections) {
    $status = $c.privateLinkServiceConnectionState.status
    Write-Host "  $($c.name): $status · '$($c.privateLinkServiceConnectionState.description)'"
    if ($status -eq 'Pending' -and $PSCmdlet.ShouldProcess($c.name, 'approve this connection')) {
        az network private-link-service connection update --resource-group $cfg.ResourceGroup --service-name pls-t109-score --name $c.name --connection-status Approved --description 'Approved by a person' --only-show-errors --output none
    }
}
