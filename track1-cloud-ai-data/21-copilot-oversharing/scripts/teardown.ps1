<#
.SYNOPSIS
    T1·21 · Puts the tenant settings back and deletes the lab site. The site goes to the SharePoint recycle bin.
.PARAMETER Groups
    Run a second time with -Groups to take the licence off and delete the two lab groups (Graph scopes: Group.ReadWrite.All,
    LicenseAssignment.ReadWrite.All).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')] param([switch] $Groups)
. "$PSScriptRoot\common.ps1"
$cfg = Import-LabConfig
$state = Get-LabState
if ($Groups) {
    Connect-LabGraph $cfg -Scopes 'Group.ReadWrite.All', 'LicenseAssignment.ReadWrite.All' -ExpectUser $cfg.OperatorUpn
    $g = 'https://graph.microsoft.com/v1.0'
    if ($state.LicenceSkuId -and $PSCmdlet.ShouldProcess($cfg.PilotGroup, 'Remove the Copilot licence')) {
        $null = Invoke-MgGraphRequest -Method POST -Uri "$g/groups/$($state.PilotGroupId)/assignLicense" -ContentType 'application/json' -Body (@{ addLicenses = @(); removeLicenses = @($state.LicenceSkuId) } | ConvertTo-Json)
        Set-LabState 'LicenceSkuId' $null
        'licence removed. If deleting the group fails, wait a few minutes and run this again.'
    }
    foreach ($pair in @($cfg.PayrollGroup, 'PayrollGroupId'), @($cfg.PilotGroup, 'PilotGroupId')) {
        $id = $state.($pair[1]); if (-not $id) { continue }
        $now = Invoke-MgGraphRequest -Method GET -Uri "$g/groups/$id`?`$select=id,displayName"
        if ($now.displayName -ne $pair[0]) { throw 'A saved group ID no longer has the lab name. Nothing deleted.' }
        if ($PSCmdlet.ShouldProcess($pair[0], 'Delete group')) { $null = Invoke-MgGraphRequest -Method DELETE -Uri "$g/groups/$id"; Set-LabState $pair[1] $null; "deleted  $($pair[0])" }
    }
    return
}
Connect-LabSharePoint $cfg
if ($null -ne $state.OldShowEveryone -and $PSCmdlet.ShouldProcess('THE WHOLE TENANT', "People picker back to $($state.OldShowEveryone)")) {
    Set-SPOTenant -ShowEveryoneExceptExternalUsersClaim ([bool]$state.OldShowEveryone); Set-LabState 'OldShowEveryone' $null; 'restored people picker'
}
if ((Get-LabSite $cfg) -and $PSCmdlet.ShouldProcess($cfg.SitePath, 'Delete site')) {
    if (-not $state.SiteMade) { throw 'This lab did not create that site, so it will not delete it.' }
    Remove-SPOSite -Identity $cfg.SiteUrl -Confirm:$false; Set-LabState 'SiteMade' $null; Set-LabState 'SiteId' $null; 'deleted  the lab site (in the recycle bin)'
}
if ($null -ne $state.OldAllowRac -and $PSCmdlet.ShouldProcess('THE WHOLE TENANT', 'Access restriction back to not allowed')) {
    Set-SPOTenant -EnableRestrictedAccessControl $false; Set-LabState 'OldAllowRac' $null; 'restored access restriction setting'
}
