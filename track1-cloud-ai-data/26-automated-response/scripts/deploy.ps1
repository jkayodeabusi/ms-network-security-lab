<# Deploys steps 1 to 7. Needs: az login, Owner on a TEST subscription, and a role that can create a user
   and grant a Graph application permission in a TEST tenant.
   -WhatIf shows the changes and deploys nothing. -BreakIt removes the approval step (step 8). #>
[CmdletBinding()]
param([switch]$WhatIf, [switch]$BreakIt)
. "$PSScriptRoot\common.ps1"
$rg = $Config.ResourceGroup
if (-not $Config.Approver) { throw 'Set Approver (your mailbox) in scripts\config.local.psd1.' }

$me = Invoke-Az ad signed-in-user show --query id -o tsv
$sentinel = Invoke-Az ad sp show --id 98785600-1bb7-4fb9-b9fa-19afe2c8a360 --query id -o tsv
$upn = Get-TestUpn
# Random per deploy, never written down.
$bytes = New-Object byte[] 24
[Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$pw = 'Aa1!' + [Convert]::ToBase64String($bytes)
$paramFile = Join-Path $StateDir 'params.json'
@{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'
   parameters = @{
       operatorObjectId = @{ value = $me }; sentinelSpObjectId = @{ value = $sentinel }
       approver = @{ value = $Config.Approver }; allowedUsers = @{ value = @($upn) }
       adminPassword = @{ value = $pw }; vmSize = @{ value = $Config.VmSize }
       requireApproval = @{ value = -not $BreakIt.IsPresent } } } |
    ConvertTo-Json -Depth 5 | Set-Content $paramFile -Encoding ascii
$template = Join-Path $PSScriptRoot '..\bicep\main.bicep'

try {
    if (-not $WhatIf) {
        foreach ($ns in 'Microsoft.OperationalInsights','Microsoft.OperationsManagement','Microsoft.SecurityInsights','Microsoft.Insights','Microsoft.Compute','Microsoft.Network','Microsoft.Logic','Microsoft.Web') {
            Invoke-Az provider register -n $ns --wait
        }
    }
    Invoke-Az group create -n $rg -l $Config.Location -o none
    if ($WhatIf) { Invoke-Az deployment group what-if -g $rg -f $template -p "@$paramFile"; return }

    # The made-up clinician. Nobody is meant to sign in as them, so the password is thrown away.
    if (-not (Invoke-Az ad user list --upn $upn --query '[].id' -o tsv)) {
        Invoke-Az ad user create --display-name 'T1-26 test clinician' --user-principal-name $upn --password $pw --force-change-password-next-sign-in true -o none
    }
    $out = Invoke-Az deployment group create -g $rg -n t126 -f $template -p "@$paramFile" --query properties.outputs -o json | ConvertFrom-Json
} finally {
    Remove-Item $paramFile -ErrorAction SilentlyContinue   # it holds the password
}
[ordered]@{
    endpoint = $out.endpoint.value; dcr = $out.dcrImmutableId.value; workspaceId = $out.workspaceId.value
    playbookPrincipalId = $out.playbookPrincipalId.value; upn = $upn
} | ConvertTo-Json | Set-Content (Join-Path $StateDir 'outputs.json') -Encoding utf8

# Step 7 · Microsoft Graph application permission: revoke sign-in sessions, and nothing else.
$graph = Invoke-Az ad sp show --id 00000003-0000-0000-c000-000000000000 -o json | ConvertFrom-Json
$role = $graph.appRoles | Where-Object value -eq 'User.RevokeSessions.All'
$url = "https://graph.microsoft.com/v1.0/servicePrincipals/$($out.playbookPrincipalId.value)/appRoleAssignments"
if (-not ((Invoke-Rest get $url).value | Where-Object appRoleId -eq $role.id)) {
    Invoke-Rest post $url @{ principalId = $out.playbookPrincipalId.value; resourceId = $graph.id; appRoleId = $role.id } | Out-Null
}
Write-Host "Deployed. Approval step: $(if ($BreakIt) { 'OFF (break-it)' } else { 'on' })."
Write-Host 'First time only: authorise the office365-t126 connection in the portal (guide step 6).'
