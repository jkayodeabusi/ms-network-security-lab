<#
.SYNOPSIS
    T1·03 · Step 1. Lists what every non-Microsoft app in the tenant can do, who said yes, and which apps hold secrets.
    Read-only. Run it every week: Microsoft's advice for larger tenants.

.DESCRIPTION
    HIGH    can read or change mail, files, chats and the like, or holds application permissions of that kind
            (no signed-in user needed), and isn't on ApprovedAppIds
    REVIEW  anything else that isn't basic sign-in, or an app with a client secret
    OK      basic sign-in only, or approved
    The verified-publisher badge is shown, but never lowers a risk: attackers have had verified badges too.

.EXAMPLE
    .\review-grants.ps1             # every non-Microsoft app
    .\review-grants.ps1 -LabOnly    # only this lab's apps (for a screen recording)
#>
[CmdletBinding()]
param([switch] $LabOnly)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -ReadOnly

$sps = @{}
foreach ($s in (Get-GraphAll -Path 'v1.0/servicePrincipals?$top=500&$select=id,appId,displayName,appOwnerOrganizationId,accountEnabled,verifiedPublisher,appRoles,servicePrincipalType')) { $sps[$s.id] = $s }
$secrets = @{}
foreach ($a in (Get-GraphAll -Path 'v1.0/applications?$top=500&$select=appId,passwordCredentials')) { $secrets[$a.appId] = @($a.passwordCredentials).Count }
$grants = @(Get-GraphAll -Path 'v1.0/oauth2PermissionGrants')

$rows = foreach ($s in $sps.Values) {
    if ($s.appOwnerOrganizationId -in $script:MicrosoftTenants -or $s.servicePrincipalType -eq 'ManagedIdentity') { continue }
    if ($LabOnly -and $s.displayName -notlike "$($cfg.Prefix) *") { continue }
    $mine = @($grants | Where-Object { $_.clientId -eq $s.id })
    $scopes = @($mine | ForEach-Object { $_.scope -split ' ' } | Where-Object { $_ } | Sort-Object -Unique)
    $roles = @(Get-GraphAll -Path "v1.0/servicePrincipals/$($s.id)/appRoleAssignments" | ForEach-Object {
        $r = $_; if ($sps[$r.resourceId]) { ($sps[$r.resourceId].appRoles | Where-Object { $_.id -eq $r.appRoleId }).value } })
    $everyone = @($mine | Where-Object { $_.consentType -eq 'AllPrincipals' }).Count -gt 0
    $risky = @($scopes | Where-Object { $_ -match $script:RiskyScope }) + @($roles | Where-Object { $_ -match $script:RiskyScope -and $_ -ne 'User.Read.All' })
    $extra = @($scopes | Where-Object { $_ -notin 'openid', 'profile', 'email', 'offline_access', 'User.Read' }) + $roles
    $nSecrets = [int]$secrets[$s.appId]
    $risk = if ($s.appId -in $cfg.ApprovedAppIds) { 'OK' } elseif ($risky) { 'HIGH' } elseif ($extra -or $nSecrets) { 'REVIEW' } else { 'OK' }
    [pscustomobject]@{
        Risk = $risk; App = $s.displayName; Enabled = $s.accountEnabled
        Verified = if ($s.verifiedPublisher.displayName) { 'yes' } else { 'no' }
        SaidYes = if ($everyone) { 'admin, for everyone' } elseif ($mine) { "$($mine.Count) user(s)" } elseif ($roles) { 'admin' } else { 'nobody yet' }
        StaysSignedIn = 'offline_access' -in $scopes
        Delegated = ($scopes | Where-Object { $_ -notin 'openid', 'profile', 'email', 'offline_access' }) -join ' '
        Application = $roles -join ' '; Secrets = $nSecrets; AppId = $s.appId
    }
}
$order = @{ HIGH = 0; REVIEW = 1; OK = 2 }
$rows = @($rows | Sort-Object { $order[$_.Risk] }, App)
$csv = Join-Path $script:StateDir ('grants-{0:yyyyMMdd-HHmmss}.csv' -f (Get-Date))
$rows | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8

Write-Step 1 'Which apps can reach our data, and who said yes?'
foreach ($r in $rows) {
    $c = @{ HIGH = 'Red'; REVIEW = 'Yellow'; OK = 'Green' }[$r.Risk]
    Write-Host ("{0,-7} {1}" -f $r.Risk, $r.App) -ForegroundColor $c
    Write-Host ("        said yes: {0} · verified: {1} · enabled: {2} · secrets: {3}" -f $r.SaidYes, $r.Verified, $r.Enabled, $r.Secrets)
    if ($r.Delegated)   { Write-Host "        as the user: $($r.Delegated)$(if ($r.StaysSignedIn) { ' (and keeps access when the user is away)' })" }
    if ($r.Application) { Write-Host "        on its own:  $($r.Application)" }
}
Write-Host ("`n{0} HIGH · {1} REVIEW · {2} OK" -f @($rows | Where-Object Risk -eq 'HIGH').Count, @($rows | Where-Object Risk -eq 'REVIEW').Count, @($rows | Where-Object Risk -eq 'OK').Count)
