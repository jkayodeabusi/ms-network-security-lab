<#
.SYNOPSIS
    T1·21 · Step 1 · Lists the sites where "Everyone except external users" appears. Read-only. Needs no Copilot licence.
    It looks at site level only, and only at sites you administer. DSPM (guide, Step 1) looks inside the files.
.PARAMETER Report
    Also asks SharePoint Advanced Management for its item-level report (HasSam = $true).
#>
param([switch] $Report)
. "$PSScriptRoot\common.ps1"
$cfg = Import-LabConfig
Connect-LabSharePoint $cfg
$open = 0; $listed = 0; $unread = 0; $i = 0; $sites = @(Get-SPOSite -Limit All)
foreach ($s in $sites) {
    try { $e = @(Get-SPOUser -Site $s.Url -Limit All | Where-Object { $_.LoginName -like '*spo-grid-all-users/*' })[0] } catch { $unread++; continue }
    if (-not $e) { continue }
    # SharePoint can list the entry on a site without giving it a group (seen live 2026-12-30). Only a group opens the whole site.
    $i++; $groups = @($e.Groups | Where-Object { $_ }).Count
    $name = if ($s.Url -eq $cfg.SiteUrl) { $cfg.SiteTitle } else { "another site ($i)" }     # other sites stay unnamed on screen
    if ($groups) { $open++; "OPEN    $name · everyone is in $groups site group(s), so the whole site is open" }
    else { $listed++; "listed  $name · in no site group: not proof of a problem, but check its files and folders" }
}
"`n$($sites.Count) sites · $open open to everyone · $listed only listed · $unread could not be read (you don't administer them)"
if ($Report) {
    if (-not $cfg.HasSam) { throw 'This report needs SharePoint Advanced Management. HasSam is off in config.' }
    $r = Start-SPODataAccessGovernanceInsight -ReportEntity EveryoneExceptExternalUsers -ReportType Snapshot
    "report   $($r.Status). Look in SharePoint admin center > Reports > Data access governance."
}
