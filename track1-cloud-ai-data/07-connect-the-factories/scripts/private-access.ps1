<#
.SYNOPSIS
    T1·07 · Step 6: publishes ONE thing (the plant line dashboard, TCP 8080) through Microsoft Entra Private Access.

.DESCRIPTION
    Before this: a Private Access (or Entra Suite) licence, Global Secure Access activated, the Private access traffic
    profile on, and the connector installed and Active on vm-t107-conn (guide Step 6, portal).
    Creates: a connector group, one private app with one app segment, a group for the engineers, and a Conditional
    Access policy that requires MFA, REPORT-ONLY unless you pass -Enforce.
    Sign-in scopes: Application.ReadWrite.All, Directory.ReadWrite.All, Group.ReadWrite.All,
    AppRoleAssignment.ReadWrite.All, NetworkAccess.ReadWrite.All, Policy.Read.All, Policy.ReadWrite.ConditionalAccess.
    NOT RUN LIVE yet: the calls follow learn.microsoft.com/graph/tutorial-entra-private-access (some are beta).

.EXAMPLE
    .\private-access.ps1 -WhatIf
    .\private-access.ps1
    .\private-access.ps1 -Remove
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Enforce, [switch] $Remove)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (-not $cfg.EnablePrivateAccess) { Write-Host 'SKIPPED: EnablePrivateAccess is off. It needs a paid licence.' -ForegroundColor Yellow; return }
if ($cfg.TenantId -like 'YOUR-*') { throw 'config: set TenantId in config.local.psd1.' }
Invoke-Az account set --subscription $cfg.SubscriptionId | Out-Null
Connect-MgGraph -TenantId $cfg.TenantId -NoWelcome -Scopes 'Application.ReadWrite.All', 'Directory.ReadWrite.All', 'Group.ReadWrite.All',
    'AppRoleAssignment.ReadWrite.All', 'NetworkAccess.ReadWrite.All', 'Policy.Read.All', 'Policy.ReadWrite.ConditionalAccess'

function Invoke-Graph {
    param([string] $Method, [string] $Path, $Body)
    $req = @{ Method = $Method; Uri = "https://graph.microsoft.com/$Path"; OutputType = 'PSObject' }
    if ($null -ne $Body) { $req.Body = ($Body | ConvertTo-Json -Depth 20); $req.ContentType = 'application/json' }
    if ($Method -ne 'GET' -and -not $PSCmdlet.ShouldProcess($Path, $Method)) { return }
    Invoke-MgGraphRequest @req
}
function Find-One { param([string] $Path, [string] $Name)
    $f = [uri]::EscapeDataString("displayName eq '$Name'")
    $hits = @((Invoke-Graph GET "v1.0/$Path`?`$filter=$f").value)
    if ($hits.Count -gt 1) { throw "Two objects in $Path are called '$Name'." }
    $hits | Select-Object -First 1
}

$appName = "$($cfg.Prefix) Plant line dashboard"
$caName = "$($cfg.Prefix) MFA for the plant line dashboard"
$pub = 'beta/onPremisesPublishingProfiles/applicationProxy'

if ($Remove) {
    $ca = @((Invoke-Graph GET 'v1.0/identity/conditionalAccess/policies').value | Where-Object { $_.displayName -eq $caName })[0]
    if ($ca) { Invoke-Graph DELETE "v1.0/identity/conditionalAccess/policies/$($ca.id)" | Out-Null }
    $app = Find-One 'applications' $appName
    if ($app) { Invoke-Graph DELETE "v1.0/applications/$($app.id)" | Out-Null }
    $g = Find-One 'groups' $cfg.EngineersGroup
    if ($g) { Invoke-Graph DELETE "v1.0/groups/$($g.id)" | Out-Null }
    Write-Host 'Removed. The connector group goes once its connector is uninstalled (portal).'
    return
}

Write-Step 6 'One app, not the whole network'
$ip = Invoke-Az vm show --resource-group $cfg.ResourceGroup --name vm-t107-line --show-details --query privateIps --output tsv
$connector = @((Invoke-Graph GET "$pub/connectors").value | Where-Object { $_.status -eq 'active' -and $_.machineName -like 'conn01*' })[0]
if (-not $connector) { throw 'No active connector on conn01. Install it first (guide Step 6).' }

$groupName = "$($cfg.Prefix) Plant"
$cg = @((Invoke-Graph GET "$pub/connectorGroups").value | Where-Object { $_.name -eq $groupName })[0]
if (-not $cg) { $cg = Invoke-Graph POST "$pub/connectorGroups" @{ name = $groupName } }
if ($cg) { Invoke-Graph POST "$pub/connectors/$($connector.id)/memberOf/`$ref" @{ '@odata.id' = "https://graph.microsoft.com/$pub/connectorGroups/$($cg.id)" } | Out-Null }

$app = Find-One 'applications' $appName
if (-not $app) {
    $made = Invoke-Graph POST 'v1.0/applicationTemplates/8adf8e6e-67b2-4cf2-a259-e3dc5476c621/instantiate' @{ displayName = $appName }
    if (-not $made) { return }   # -WhatIf
    $app = $made.application
    Start-Sleep -Seconds 30
}
Invoke-Graph PATCH "beta/applications/$($app.id)" @{ onPremisesPublishing = @{ applicationType = 'nonwebapp'; isAccessibleViaZTNAClient = $true } } | Out-Null
Invoke-Graph PUT "beta/applications/$($app.id)/connectorGroup/`$ref" @{ '@odata.id' = "https://graph.microsoft.com/$pub/connectorGroups/$($cg.id)" } | Out-Null
$segments = "beta/applications/$($app.id)/onPremisesPublishing/segmentsConfiguration/microsoft.graph.ipSegmentConfiguration/applicationSegments"
if (-not @((Invoke-Graph GET $segments).value | Where-Object { $_.destinationHost -eq $ip })) {
    Invoke-Graph POST $segments @{ destinationHost = $ip; destinationType = 'ipAddress'; port = 0; ports = @('8080-8080'); protocol = 'tcp' } | Out-Null
}

# Only the engineers, not everyone.
$group = Find-One 'groups' $cfg.EngineersGroup
if (-not $group) { $group = Invoke-Graph POST 'v1.0/groups' @{ displayName = $cfg.EngineersGroup; mailNickname = 't107-plant-engineers'; mailEnabled = $false; securityEnabled = $true } }
$sp = Find-One 'servicePrincipals' $appName
if ($group -and $sp) {
    Invoke-Graph PATCH "v1.0/servicePrincipals/$($sp.id)" @{ appRoleAssignmentRequired = $true } | Out-Null
    if (-not @((Invoke-Graph GET "v1.0/servicePrincipals/$($sp.id)/appRoleAssignedTo").value | Where-Object { $_.principalId -eq $group.id })) {
        $role = @($sp.appRoles | Where-Object { $_.displayName -eq 'User' })[0]
        $roleId = if ($role) { $role.id } else { '00000000-0000-0000-0000-000000000000' }
        Invoke-Graph POST "v1.0/servicePrincipals/$($sp.id)/appRoleAssignedTo" @{ principalId = $group.id; resourceId = $sp.id; appRoleId = $roleId } | Out-Null
    }
}

$state = if ($Enforce) { 'enabled' } else { 'enabledForReportingButNotEnforced' }
$ca = @{ displayName = $caName; state = $state
    conditions = @{ users = @{ includeGroups = @($group.id) }; applications = @{ includeApplications = @($app.appId) }; clientAppTypes = @('all') }
    grantControls = @{ operator = 'OR'; builtInControls = @('mfa') } }
$was = @((Invoke-Graph GET 'v1.0/identity/conditionalAccess/policies').value | Where-Object { $_.displayName -eq $caName })[0]
if ($was) { Invoke-Graph PATCH "v1.0/identity/conditionalAccess/policies/$($was.id)" $ca | Out-Null }
else { Invoke-Graph POST 'v1.0/identity/conditionalAccess/policies' $ca | Out-Null }
Write-Host "  Published $appName at ${ip}:8080. Conditional Access: $state"
