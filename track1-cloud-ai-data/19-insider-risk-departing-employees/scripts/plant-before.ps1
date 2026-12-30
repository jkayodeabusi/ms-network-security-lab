<#
.SYNOPSIS
    T1·19 · The "before": two people who have resigned, a site full of made-up formulas, and HR's own list.

.DESCRIPTION
    Makes two test users (random passwords that are thrown away), licences them, puts them in a group and on one SharePoint site with
    sample files, and writes state/hr-roster.csv. The dates are fixed the first time, so later runs don't move them.
    Graph scopes: User.ReadWrite.All, Group.ReadWrite.All, Sites.ReadWrite.All, LicenseAssignment.ReadWrite.All, Organization.Read.All
.EXAMPLE
    .\plant-before.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -Scopes 'User.ReadWrite.All', 'Group.ReadWrite.All', 'Sites.ReadWrite.All', 'LicenseAssignment.ReadWrite.All', 'Organization.Read.All'

# Licences: check there are enough seats before making anyone
$have = @(Get-GraphAll -Path 'v1.0/subscribedSkus')
$skuIds = foreach ($s in $cfg.LicenceSkus) {
    $m = $have | Where-Object { $_.skuPartNumber -eq $s } | Select-Object -First 1
    if (-not $m) { throw "No licence called '$s'. This tenant has: $(@($have.skuPartNumber) -join ', '). Set LicenceSkus in config.local.psd1." }
    $free = [int]$m.prepaidUnits.enabled - [int]$m.consumedUnits
    if ($m.capabilityStatus -ne 'Enabled') { throw "Licence '$s' is $($m.capabilityStatus), not Enabled." }
    # People from an earlier run already hold their seats
    $need = @($cfg.Leavers | Where-Object { $p = Get-UserByUpn (Get-Upn $_); -not $p -or @($p.assignedLicenses.skuId) -notcontains $m.skuId }).Count
    if ($free -lt $need) { throw "Licence '$s' has $free free seats and this lab needs $need." }
    $m.skuId
}

$ids = foreach ($l in $cfg.Leavers) {
    $upn = Get-Upn $l
    $u = Get-UserByUpn $upn
    if (-not $u) {
        $pw = -join ((48..57) + (65..90) + (97..122) + (33, 35, 36, 37, 42) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
        $u = Invoke-Graph -Method POST -Path 'v1.0/users' -What "test user $($l.Alias)" -Body @{
            accountEnabled = $true; displayName = $l.DisplayName; mailNickname = $l.Alias; userPrincipalName = $upn
            usageLocation = $cfg.UsageLocation; passwordProfile = @{ forceChangePasswordNextSignIn = $true; password = $pw } }
        $pw = $null
    }
    if ($u) {
        $missing = @($skuIds | Where-Object { @($u.assignedLicenses.skuId) -notcontains $_ })
        if ($missing.Count) {
            Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path "v1.0/users/$($u.id)/assignLicense" -What "licence for $($l.Alias)" -Body @{
                addLicenses = @($missing | ForEach-Object { @{ skuId = $_ } }); removeLicenses = @() } } | Out-Null
        }
        $u.id
    }
}

$me = Get-UserByUpn $cfg.OperatorUpn
if (-not $me) { throw 'OperatorUpn was not found in this tenant.' }
$bind = { param($list) @($list | ForEach-Object { "https://graph.microsoft.com/v1.0/users/$_" }) }
if (-not (Get-OneByName -Path 'groups' -Name $script:GroupName)) {
    # The people the policies apply to
    $body = @{ displayName = (Get-LabName $script:GroupName); mailNickname = 't119leavers'; mailEnabled = $false; securityEnabled = $true }
    if ($ids) { $body['members@odata.bind'] = @(& $bind $ids) }
    Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path 'v1.0/groups' -What 'group: leavers' -Body $body } | Out-Null
}
$site = Get-OneByName -Path 'groups' -Name $script:SiteName
if (-not $site) {
    $site = Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path 'v1.0/groups' -What 'group and site: formulations' -Body @{
        displayName = (Get-LabName $script:SiteName); mailNickname = 't119formulations'; mailEnabled = $true; securityEnabled = $false
        groupTypes = @('Unified'); visibility = 'Private'
        'owners@odata.bind' = @(& $bind $me.id); 'members@odata.bind' = @(& $bind (@($me.id) + @($ids))) } }
}
if ($site) {
    # A new group's site can take a few minutes to appear
    $drive = Invoke-WithRetry -Tries 20 -Do { Invoke-Graph -Method GET -Path "v1.0/groups/$($site.id)/drive?`$select=id" }
    $names = @(Get-GraphAll -Path "v1.0/drives/$($drive.id)/root/children?`$select=name&`$top=200" | ForEach-Object name)
    for ($i = 1; $i -le $cfg.SampleFiles; $i++) {
        $n = 'formula-{0:d3}.txt' -f $i
        if ($names -notcontains $n) {
            Invoke-Graph -Method PUT -Path "v1.0/drives/$($drive.id)/root:/$n`:/content" -What $n -Body "SAMPLE ONLY. Made-up formulation $i for a training lab. Coating batch $(1000 + $i), pH 6.$($i % 10)." | Out-Null
        }
    }
}

# HR's own list. Written once: HR doesn't change a resignation date because a script ran again.
if (-not (Test-Path $script:Roster) -and $PSCmdlet.ShouldProcess('state/hr-roster.csv', 'write')) {
    $cfg.Leavers | ForEach-Object {
        [pscustomobject]@{ UserPrincipalName = Get-Upn $_
            ResignationDate = [DateTime]::UtcNow.AddDays(-$_.ResignedDaysAgo).ToString('yyyy-MM-ddTHH:mm:ss.ffffffZ')
            LastWorkingDate = [DateTime]::UtcNow.AddDays($_.LastDayInDays).ToString('yyyy-MM-ddTHH:mm:ss.ffffffZ') }
    } | Export-Csv -Path $script:Roster -NoTypeInformation -Encoding UTF8
}
Write-Host "`nPlanted. HR knows about $($cfg.Leavers.Count) leavers. Purview knows about none of them yet."
