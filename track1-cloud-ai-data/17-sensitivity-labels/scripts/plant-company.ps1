<#
.SYNOPSIS
    T1·17 · The "before" state: three groups, one trial site, two test users, and a contractor who can open the site.
.DESCRIPTION
    Needs Microsoft.Graph.Authentication and two free E5 seats. Run as Global Administrator of the DEV tenant. Supports -WhatIf.
    Also turns on label support for groups (EnableMIPLabels) and remembers the old value for teardown.ps1.
#>
[CmdletBinding(SupportsShouldProcess)] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (-not $PSCmdlet.ShouldProcess($cfg.UpnSuffix, 'create 2 users, 3 groups and 1 site, and turn on labels for groups')) { return }
Connect-LabGraph -Config $cfg

function New-Password {
    $b = New-Object byte[] 24; $r = [Security.Cryptography.RandomNumberGenerator]::Create(); $r.GetBytes($b); $r.Dispose()
    [Convert]::ToBase64String($b) + 'aA1!'
}
function Set-TestUser { param($User)
    $upn = "$($User.Alias)@$($cfg.UpnSuffix)"
    $hit = @((Invoke-Graph -Path "users?`$filter=userPrincipalName eq '$upn'").value)[0]
    if ($hit) { return $hit }
    # The password is random and never shown. Reset it in the admin center when you want to sign in as the contractor.
    Invoke-Graph -Method POST -Path 'users' -Body @{ accountEnabled = $true; displayName = $User.DisplayName; mailNickname = $User.Alias
        userPrincipalName = $upn; usageLocation = $cfg.UsageLocation
        passwordProfile = @{ password = New-Password; forceChangePasswordNextSignIn = $true } }
}
function Set-TestGroup { param([string] $Name, [string] $Alias, [string[]] $MemberIds, [string] $OwnerId)
    $g = Get-ByName -Kind 'groups' -Name $Name
    if (-not $g) {
        $g = Invoke-Graph -Method POST -Path 'groups' -Body @{ displayName = $Name; mailNickname = $Alias; mailEnabled = $true; securityEnabled = $true
            groupTypes = @('Unified'); visibility = 'Private'; 'owners@odata.bind' = @("https://graph.microsoft.com/v1.0/users/$OwnerId") }
        Start-Sleep -Seconds 15
    }
    $have = @((Invoke-Graph -Path "groups/$($g.id)/members?`$select=id").value.id)
    foreach ($m in $MemberIds | Where-Object { $have -notcontains $_ }) {
        Invoke-Graph -Method POST -Path "groups/$($g.id)/members/`$ref" -Body @{ '@odata.id' = "https://graph.microsoft.com/v1.0/directoryObjects/$m" } | Out-Null
    }
    Invoke-Graph -Path "groups/$($g.id)?`$select=id,displayName,mail"
}

$me = Invoke-Graph -Path 'me?$select=id'
$clin = Set-TestUser $cfg.ClinicalUser
$con  = Set-TestUser $cfg.ContractorUser
# A mailbox and the right to use labels. Office 365 E5 + EMS E5, or Microsoft 365 E5. Deleting the users frees the seats.
$skus = @((Invoke-Graph -Path 'subscribedSkus').value | Where-Object { $_.skuPartNumber -in 'SPE_E5', 'ENTERPRISEPREMIUM', 'EMSPREMIUM' -and $_.prepaidUnits.enabled -gt $_.consumedUnits })
if (-not $skus) { throw 'No free E5 licence seat for the test users.' }
foreach ($u in $clin, $con) {
    $have = @((Invoke-Graph -Path "users/$($u.id)?`$select=assignedLicenses").assignedLicenses.skuId)
    $add = @($skus | Where-Object { $have -notcontains $_.skuId } | ForEach-Object { @{ skuId = $_.skuId } })
    if ($add) { Invoke-Graph -Method POST -Path "users/$($u.id)/assignLicense" -Body @{ addLicenses = $add; removeLicenses = @() } | Out-Null }
}
# Rights add up across groups, so the contractor must NOT be in the clinical group: only in the site group and their own.
$site  = Set-TestGroup -Name $Names.SiteGroup -Alias 't117-brk204' -MemberIds $me.id, $clin.id, $con.id -OwnerId $me.id
$cgrp  = Set-TestGroup -Name $Names.ClinicalGroup -Alias 't117-clinical' -MemberIds $me.id, $clin.id -OwnerId $me.id
$xgrp  = Set-TestGroup -Name $Names.ContractorGroup -Alias 't117-contractors' -MemberIds @($con.id) -OwnerId $me.id

$url = $null
for ($i = 0; -not $url -and $i -lt 20; $i++) {
    try { $s = Invoke-Graph -Path "groups/$($site.id)/sites/root?`$select=id,webUrl"; $url = $s.webUrl }
    catch { if ("$_" -notmatch 'NotFound|not found|404|resourceNotFound|423|locked') { throw }; Start-Sleep -Seconds 15 }
}
if (-not $url) { throw 'The site is not ready yet. Run this script again in a few minutes.' }

# Labels for groups and sites: one tenant-wide directory setting. Keep the first value we saw, even on a second run.
$before = if (Test-Path $script:SitePath) { (Get-Company).GroupSettingBefore }
$set = @((Invoke-Graph -Path 'groupSettings').value | Where-Object { $_.displayName -eq 'Group.Unified' })[0]
if ($set) {
    $now = ($set.values | Where-Object name -eq 'EnableMIPLabels').value
    if (-not $before) { $before = "$now" }
}
elseif (-not $before) { $before = 'NoSetting' }
# Save first, change second: teardown can always put it back.
[pscustomobject]@{ SiteId = $s.id; SiteUrl = $url; SiteGroupId = $site.id; ClinicalMail = $cgrp.mail; ContractorMail = $xgrp.mail; GroupSettingBefore = $before } |
    ConvertTo-Json | Set-Content -Path $script:SitePath -Encoding UTF8
if ($set) {
    if ($now -ne 'True') {
        $values = @($set.values | ForEach-Object { @{ name = $_.name; value = $(if ($_.name -eq 'EnableMIPLabels') { 'True' } else { $_.value }) } })
        Invoke-Graph -Method PATCH -Path "groupSettings/$($set.id)" -Body @{ values = $values } | Out-Null
    }
} else {
    $t = @((Invoke-Graph -Path 'groupSettingTemplates').value | Where-Object displayName -eq 'Group.Unified')[0]
    $values = @($t.values | ForEach-Object { @{ name = $_.name; value = $(if ($_.name -eq 'EnableMIPLabels') { 'True' } else { "$($_.defaultValue)" }) } })
    Invoke-Graph -Method POST -Path 'groupSettings' -Body @{ templateId = $t.id; values = $values } | Out-Null
}
Write-Host "Ready: 2 licensed users, 3 groups, 1 trial site. The contractor can open the site.`nNext: deploy.ps1"
