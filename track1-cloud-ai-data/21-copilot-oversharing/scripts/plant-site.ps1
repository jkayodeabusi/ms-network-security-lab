<#
.SYNOPSIS
    T1·21 · Step 0a · Plants the problem: a People team site that everyone in the company can read.
    Role: SharePoint Administrator. The file in it is made up.
#>
[CmdletBinding(SupportsShouldProcess)] param()
. "$PSScriptRoot\common.ps1"
$cfg = Import-LabConfig
Connect-LabSharePoint $cfg
if (Get-LabSite $cfg) { "found    $($cfg.SiteTitle)" }
elseif ($PSCmdlet.ShouldProcess($cfg.SitePath, 'Create site')) {
    New-SPOSite -Url $cfg.SiteUrl -Title $cfg.SiteTitle -Owner $cfg.OperatorUpn -StorageQuota 1024 -Template 'STS#3'
    Set-LabState 'SiteMade' $true
    "created  $($cfg.SiteTitle)"
}
if ($PSCmdlet.ShouldProcess($cfg.SitePath, 'Let everyone except external users read it')) {
    Add-SPOUser -Site $cfg.SiteUrl -LoginName $cfg.Everyone -Group (Get-VisitorsGroup $cfg) | Out-Null
    'opened   Everyone except external users can read the site. That is the problem we fix.'
}
