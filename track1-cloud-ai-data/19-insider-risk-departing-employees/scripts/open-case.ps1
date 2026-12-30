<#
.SYNOPSIS
    T1·19 · Step 8 · Opens the eDiscovery case: hold first, then search.
.DESCRIPTION
    A person decides to run this, after reading the alert. Nothing here runs by itself.
    The hold covers the leaver's mailbox, OneDrive and the formulations site. The search only counts. It exports nothing.
    Graph scopes: eDiscovery.ReadWrite.All, Group.Read.All, Sites.Read.All, User.Read.All. Role: eDiscovery Manager.
.EXAMPLE
    .\open-case.ps1 -Alias t119.chemist -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param([string] $Alias = 't119.chemist')
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$leaver = $cfg.Leavers | Where-Object { $_.Alias -eq $Alias }
if (-not $leaver) { throw "$Alias isn't one of this lab's leavers." }
Connect-LabGraph -Config $cfg -Scopes 'eDiscovery.ReadWrite.All', 'Group.Read.All', 'Sites.Read.All', 'User.Read.All'
$site = Get-OneByName -Path 'groups' -Name $script:SiteName
if (-not $site) { throw 'The formulations site is missing. Run plant-before.ps1 first.' }
$siteUrl = (Invoke-Graph -Method GET -Path "v1.0/groups/$($site.id)/sites/root?`$select=webUrl").webUrl
$mail = Get-Upn $leaver
$urls = @((Get-OneDriveUrl $leaver), $siteUrl)

Write-Step 8 'Hold first, then search'
$case = Get-CaseByName
if (-not $case) { $case = Invoke-Graph -Method POST -Path 'v1.0/security/cases/ediscoveryCases' -What 'eDiscovery case' -Body @{ displayName = (Get-LabName $script:CaseName); description = 'T1-19 lab. Made-up people and files.' } }
if (-not $case) { return }      # -WhatIf
$base = "v1.0/security/cases/ediscoveryCases/$($case.id)"

$hold = Get-GraphAll -Path "$base/legalHolds" | Where-Object { $_.displayName -eq 'Leaver hold' } | Select-Object -First 1
if (-not $hold) { $hold = Invoke-Graph -Method POST -Path "$base/legalHolds" -What 'hold' -Body @{ displayName = 'Leaver hold'; description = 'Everything, no query' } }
if ($hold) {
    # Each source on its own, so a run that stopped halfway can be finished by running it again
    if (@(Get-GraphAll -Path "$base/legalHolds/$($hold.id)/userSources" | ForEach-Object email) -notcontains $mail) {
        Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path "$base/legalHolds/$($hold.id)/userSources" -What 'hold: mailbox' -Body @{ email = $mail; includedSources = 'mailbox' } } | Out-Null
    }
    $held = @(Get-GraphAll -Path "$base/legalHolds/$($hold.id)/siteSources" | ForEach-Object { "$($_.site.webUrl)".TrimEnd('/') })
    foreach ($u in $urls) {
        if ($held -notcontains $u.TrimEnd('/')) { Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path "$base/legalHolds/$($hold.id)/siteSources" -What 'hold: site' -Body @{ site = @{ webUrl = $u } } } | Out-Null }
    }
}

$search = Get-GraphAll -Path "$base/searches" | Where-Object { $_.displayName -eq 'Formulas' } | Select-Object -First 1
if (-not $search) {
    $search = Invoke-Graph -Method POST -Path "$base/searches" -What 'search' -Body @{ displayName = 'Formulas'; contentQuery = 'formulation'; dataSourceScopes = 'none' }
    if ($search) {
        Invoke-Graph -Method POST -Path "$base/searches/$($search.id)/additionalSources" -What 'search: mailbox' -Body @{ '@odata.type' = 'microsoft.graph.security.userSource'; email = $mail } | Out-Null
        foreach ($u in $urls) { Invoke-Graph -Method POST -Path "$base/searches/$($search.id)/additionalSources" -What 'search: site' -Body @{ '@odata.type' = 'microsoft.graph.security.siteSource'; site = @{ webUrl = $u } } | Out-Null }
    }
}
if ($search) {
    Invoke-Graph -Method POST -Path "$base/searches/$($search.id)/estimateStatistics" -What 'count matches' -Body @{ statisticsOptions = 'includeQueryStats' } | Out-Null
    Write-Host '  Case open. The hold can take up to 24 hours. The count shows in Purview > eDiscovery when it finishes.'
}
