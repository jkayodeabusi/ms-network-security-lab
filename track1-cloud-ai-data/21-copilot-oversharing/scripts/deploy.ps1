<#
.SYNOPSIS
    T1·21 · Steps 2 to 4 · Fixes the lab site before Copilot arrives. Touches the lab site only, unless you add -Enforce.
    Role: SharePoint Administrator.
.PARAMETER Enforce
    Also changes TENANT-WIDE settings: hides "Everyone except external users" in the people picker, and (with HasSam) allows
    site-level access restriction. The old values are saved, and teardown.ps1 puts them back.
#>
[CmdletBinding(SupportsShouldProcess)] param([switch] $Enforce)
. "$PSScriptRoot\common.ps1"
$cfg = Import-LabConfig
$state = Get-LabState
if (-not $state.PayrollGroupId) { throw 'Run plant-site.ps1 and plant-graph.ps1 first.' }
Connect-LabSharePoint $cfg
if (-not (Get-LabSite $cfg)) { throw 'The lab site does not exist. Run plant-site.ps1.' }
$payroll = "c:0t.c|tenant|$($state.PayrollGroupId)"

if (-not $cfg.FixedFirst) {
    # The break-it: Copilot first, clean-up later. Puts the site back to the way we found it.
    if ($PSCmdlet.ShouldProcess($cfg.SitePath, 'Put the site back to open')) {
        if ($cfg.HasSam) {
            Set-SPOSite -Identity $cfg.SiteUrl -RestrictContentOrgWideSearch $false
            if ((Get-SPOTenant).EnableRestrictedAccessControl) { Set-SPOSite -Identity $cfg.SiteUrl -ClearRestrictedAccessControl }
        }
        Add-SPOUser -Site $cfg.SiteUrl -LoginName $cfg.Everyone -Group (Get-VisitorsGroup $cfg) | Out-Null
        'BROKEN ON PURPOSE  FixedFirst is off: everyone can read the People team site again.'
    }
    return
}

# Step 2 · Fix the permission. This is the real fix, and it needs no Copilot licence.
if ($PSCmdlet.ShouldProcess($cfg.SitePath, 'Step 2: payroll in, everyone out')) {
    Add-SPOUser -Site $cfg.SiteUrl -LoginName $payroll -Group (Get-VisitorsGroup $cfg) | Out-Null
    foreach ($claim in $cfg.Everyone, 'c:0(.s|true') {          # "Everyone except external users", and plain "Everyone"
        foreach ($group in (Get-EntryGroups $cfg $claim)) { Remove-SPOUser -Site $cfg.SiteUrl -LoginName $claim -Group $group }
        if (@(Get-EntryGroups $cfg $claim).Count) { throw 'Step 2 did not work: everyone is still in a site group.' }
    }
    if (-not @(Get-EntryGroups $cfg $payroll).Count) { throw 'Step 2 did not work: payroll is not in a site group.' }
    'Step 2   payroll can read the site, everyone else is out'
}
# Step 3 · Stop it drifting back: no outside sharing, and new links go to named people.
if ($PSCmdlet.ShouldProcess($cfg.SitePath, 'Step 3: sharing settings')) {
    Set-SPOSite -Identity $cfg.SiteUrl -SharingCapability Disabled -DefaultSharingLinkType Direct
    'Step 3   sharing: inside only, links go to named people'
}
if ($Enforce -and $PSCmdlet.ShouldProcess('THE WHOLE TENANT', 'Step 3: hide "Everyone except external users" in the people picker')) {
    if ($null -eq $state.OldShowEveryone) { Set-LabState 'OldShowEveryone' ([bool](Get-SPOTenant).ShowEveryoneExceptExternalUsersClaim) }
    Set-SPOTenant -ShowEveryoneExceptExternalUsersClaim $false
    'Step 3   tenant: the "everyone" choice is hidden in the people picker'
}
# Step 4 · A second lock, and a site Copilot can't discover. Needs SharePoint Advanced Management.
if (-not $cfg.HasSam) { 'Step 4   SKIPPED: needs a Copilot licence, SAM Plan 1 or E7 (HasSam is off)'; return }
if ($PSCmdlet.ShouldProcess($cfg.SitePath, 'Step 4: Restricted Content Discovery')) {
    Set-SPOSite -Identity $cfg.SiteUrl -RestrictContentOrgWideSearch $true
    'Step 4   Copilot and company-wide search no longer discover the site'
}
$allowed = [bool](Get-SPOTenant).EnableRestrictedAccessControl
if (-not $allowed -and $Enforce -and $PSCmdlet.ShouldProcess('THE WHOLE TENANT', 'Step 4: allow site-level access restriction')) {
    if ($null -eq $state.OldAllowRac) { Set-LabState 'OldAllowRac' $false }
    Set-SPOTenant -EnableRestrictedAccessControl $true
    'Step 4   tenant: access restriction allowed. It can take an hour. Then run deploy.ps1 again.'
    return
}
if (-not $allowed) { 'Step 4   access restriction is not allowed in this tenant yet: run again with -Enforce'; return }
if ($PSCmdlet.ShouldProcess($cfg.SitePath, 'Step 4: Restricted Access Control, payroll only')) {
    Set-SPOSite -Identity $cfg.SiteUrl -RestrictedAccessControl $true
    Set-SPOSite -Identity $cfg.SiteUrl -RestrictedAccessControlGroups $state.PayrollGroupId
    'Step 4   only payroll gets in, whatever anybody shares later'
}
