<#
.SYNOPSIS
    T1·19 · Removes what the scripts made. Asks before it starts.
.DESCRIPTION
    Export your evidence first: deleting the case releases the hold, and deleting the users starts the clock on their mail and files.
    Portal items (Insider Risk policies, settings, the connector, Adaptive Protection) are listed at the end. No documented API removes them.
.EXAMPLE
    .\teardown.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -Scopes 'Application.ReadWrite.All', 'Group.ReadWrite.All', 'User.ReadWrite.All', 'Policy.Read.All', 'Policy.ReadWrite.ConditionalAccess', 'eDiscovery.ReadWrite.All'
if (-not $WhatIfPreference) {
    if (-not $PSCmdlet.ShouldProcess("the $($cfg.Prefix) case and hold, policies, app, 2 groups with their site, and $($cfg.Leavers.Count) test users", 'delete')) { return }
    $ConfirmPreference = 'None'   # one clear question, not twenty
}
# 1 · Hold, then case
$case = Get-CaseByName
if ($case) {
    $base = "v1.0/security/cases/ediscoveryCases/$($case.id)"
    Get-GraphAll -Path "$base/legalHolds" | ForEach-Object { Invoke-Graph -Method DELETE -Path "$base/legalHolds/$($_.id)" -What 'hold' | Out-Null }
    Invoke-Graph -Method DELETE -Path $base -What $case.displayName | Out-Null
}
# 2 · Policies
$ca = Get-CaPolicy
if ($ca) { Invoke-Graph -Method DELETE -Path "v1.0/identity/conditionalAccess/policies/$($ca.id)" -What $ca.displayName | Out-Null }
Invoke-PurviewPart Remove      # DLP, audit retention, and only the role groups this lab added you to
# 3 · App, groups, users
$app = Get-OneByName -Path 'applications' -Name $script:AppName
if ($app) { Invoke-Graph -Method DELETE -Path "v1.0/applications/$($app.id)" -What $app.displayName | Out-Null }
foreach ($g in $script:SiteName, $script:GroupName) { $x = Get-OneByName -Path 'groups' -Name $g; if ($x) { Invoke-Graph -Method DELETE -Path "v1.0/groups/$($x.id)" -What $x.displayName | Out-Null } }
foreach ($l in $cfg.Leavers) { $x = Get-UserByUpn (Get-Upn $l); if ($x) { Invoke-Graph -Method DELETE -Path "v1.0/users/$($x.id)" -What "test user $($l.Alias)" | Out-Null } }
Write-Portal 'now remove by hand (guide, Teardown): turn Adaptive Protection off, delete both Insider Risk policies, delete the HR connector, put the settings back.'
