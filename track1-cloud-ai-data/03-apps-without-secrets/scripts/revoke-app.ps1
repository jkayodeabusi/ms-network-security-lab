<#
.SYNOPSIS
    T1·03 · Step 2. Cuts one app off: switches it off, removes every permission it holds, and signs its users out.

.DESCRIPTION
    A password reset or MFA does NOT remove an app's grant. This does, in this order:
      1. Disable the app's service principal, so it gets no new tokens.
      2. Save, then delete, every delegated grant and application permission it holds.
      3. Revoke the refresh tokens of the users who said yes.
    An access token that is already out stays valid until it expires (usually about an hour).
    By default it only touches this lab's apps. -AllowAnyApp lifts that; Microsoft's own apps are always refused.

.EXAMPLE
    .\revoke-app.ps1 -WhatIf
    .\revoke-app.ps1
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([string] $DisplayName, [switch] $AllowAnyApp)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (-not $DisplayName) { $DisplayName = "$($cfg.Prefix) $script:AiAppName" }
if ($DisplayName -notlike "$($cfg.Prefix) *" -and -not $AllowAnyApp) { throw "'$DisplayName' isn't one of this lab's apps. Add -AllowAnyApp if you're sure." }
Connect-LabGraph -Config $cfg
$sp = Get-ByName -Type servicePrincipals -DisplayName $DisplayName
if (-not $sp) { throw "No enterprise app called '$DisplayName'." }
if ($sp.appOwnerOrganizationId -in $script:MicrosoftTenants) { throw 'That app belongs to Microsoft. Stopped.' }

Write-Step 2 "Cut off '$DisplayName'"
$grants = @(Get-GraphAll -Path "v1.0/servicePrincipals/$($sp.id)/oauth2PermissionGrants")
$roles  = @(Get-GraphAll -Path "v1.0/servicePrincipals/$($sp.id)/appRoleAssignments")
$users  = @($grants | Where-Object { $_.consentType -eq 'Principal' } | ForEach-Object { $_.principalId } | Sort-Object -Unique)
if (-not $PSCmdlet.ShouldProcess("$DisplayName · $($grants.Count) grant(s), $($roles.Count) application permission(s), sessions of $($users.Count) user(s)", 'disable, revoke and sign out')) { return }

# Evidence first: what it held, and who said yes.
@{ app = $sp.displayName; appId = $sp.appId; when = (Get-Date).ToUniversalTime().ToString('s') + 'Z'; grants = $grants; roles = $roles } |
    ConvertTo-Json -Depth 10 | Set-Content -Path (Join-Path $script:StateDir ('revoked-{0:yyyyMMdd-HHmmss}.json' -f (Get-Date))) -Encoding UTF8
Invoke-Graph -Method PATCH -Path "v1.0/servicePrincipals/$($sp.id)" -Body @{ accountEnabled = $false } -Confirm:$false | Out-Null
Write-Host '  1. App switched off: no new tokens'
foreach ($g in $grants) { Invoke-Graph -Method DELETE -Path "v1.0/oauth2PermissionGrants/$($g.id)" -Confirm:$false | Out-Null }
foreach ($r in $roles)  { Invoke-Graph -Method DELETE -Path "v1.0/servicePrincipals/$($sp.id)/appRoleAssignments/$($r.id)" -Confirm:$false | Out-Null }
Write-Host "  2. Removed $($grants.Count) user consent(s) and $($roles.Count) application permission(s)"
foreach ($u in $users)  { Invoke-Graph -Method POST -Path "v1.0/users/$u/revokeSignInSessions" -Confirm:$false | Out-Null }
Write-Host "  3. Signed out $($users.Count) user(s): their refresh tokens no longer work"
Write-Host '  Tokens already out can last until they expire. Next: search the audit log for what the app read (guide Step 2).'
