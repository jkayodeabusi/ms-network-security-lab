<#
.SYNOPSIS
    T1·20 · Makes the pilot: one licensed test adviser, and one private Microsoft 365 group with its SharePoint site.
.DESCRIPTION
    Run it in its own PowerShell window: Graph and Exchange Online can't share one. The password is random and thrown away.
    Department is set to the one the adaptive scope looks for. -WhatIf shows every change and makes none.
    Graph scopes: User.ReadWrite.All, Group.ReadWrite.All, Sites.ReadWrite.All, LicenseAssignment.ReadWrite.All, Organization.Read.All
#>
[CmdletBinding(SupportsShouldProcess)] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$name = "$($cfg.Prefix) Client Adviser"; $siteName = "$($cfg.Prefix) Client files"
$g = 'https://graph.microsoft.com/v1.0'
Connect-MgGraph -TenantId $cfg.TenantId -Scopes 'User.ReadWrite.All', 'Group.ReadWrite.All', 'Sites.ReadWrite.All', 'LicenseAssignment.ReadWrite.All', 'Organization.Read.All' -NoWelcome
$ctx = Get-MgContext
if ($ctx.TenantId -ne $cfg.TenantId -or $ctx.Account -ne $cfg.OperatorUpn) { Disconnect-MgGraph | Out-Null; throw 'Signed in to a different tenant or account from the one in config. Stopped.' }

function Read-Graph { param([string] $Path) Invoke-MgGraphRequest -Method GET -Uri "$g/$Path" -OutputType PSObject }
function Send-Graph { param([string] $Method, [string] $Path, $Body) Invoke-MgGraphRequest -Method $Method -Uri "$g/$Path" -Body ($Body | ConvertTo-Json -Depth 8) -ContentType 'application/json' -OutputType PSObject }
function Wait-For {
    # A new object takes a moment to spread. Only "not found yet" is retried.
    param([scriptblock] $Do)
    for ($i = 1; ; $i++) { try { return & $Do } catch { if ($i -ge 20 -or "$_ $($_.ErrorDetails)" -notmatch 'not found|NotFound|does not exist|404') { throw }; Write-Host "  not ready yet, try $i"; Start-Sleep 15 } }
}
function Find-User { @((Read-Graph "users?`$filter=userPrincipalName eq '$($cfg.PilotMailbox)'&`$select=id,displayName,department,assignedLicenses").value) | Select-Object -First 1 }
function Find-Site { @((Read-Graph "groups?`$filter=displayName eq '$siteName'").value) | Select-Object -First 1 }

$skus = @((Read-Graph 'subscribedSkus').value)
$want = foreach ($s in $cfg.LicenceSkus) {
    $m = $skus | Where-Object { $_.skuPartNumber -eq $s -and $_.capabilityStatus -eq 'Enabled' } | Select-Object -First 1
    if (-not $m) { throw "No active licence called '$s'. This tenant has: $($skus.skuPartNumber -join ', ')." }
    $m
}
$u = Find-User
if ($u -and $u.displayName -ne $name) { throw 'PilotMailbox belongs to somebody this script did not make. Stopped.' }
$missing = @($want | Where-Object { -not $u -or @($u.assignedLicenses.skuId) -notcontains $_.skuId })
foreach ($m in $missing) { if ([int] $m.prepaidUnits.enabled - [int] $m.consumedUnits -lt 1) { throw "No free seat for '$($m.skuPartNumber)'." } }
if (-not $u) {
    Invoke-Change "Create test user '$name' (Department = $($cfg.Department))" {
        $pw = -join ((48..57) + (65..90) + (97..122) + (33, 35, 36, 37, 42) | Get-Random -Count 32 | ForEach-Object { [char] $_ })
        Send-Graph POST 'users' @{ accountEnabled = $true; displayName = $name; mailNickname = $cfg.PilotMailbox.Split('@')[0]; userPrincipalName = $cfg.PilotMailbox
            department = $cfg.Department; usageLocation = $cfg.UsageLocation; passwordProfile = @{ forceChangePasswordNextSignIn = $true; password = $pw } }
    }
}
if ($missing.Count) {
    Invoke-Change "Give the test user: $($missing.skuPartNumber -join ', ')" { Wait-For { $x = Find-User; if (-not $x) { throw 'user not found yet' }
        Send-Graph POST "users/$($x.id)/assignLicense" @{ addLicenses = @($missing | ForEach-Object { @{ skuId = $_.skuId } }); removeLicenses = @() } } }
}
if (-not (Find-Site)) {
    Invoke-Change "Create private group and site '$siteName'" { Wait-For { $x = Find-User; if (-not $x) { throw 'user not found yet' }
        $me = (Read-Graph "users/$($cfg.OperatorUpn)?`$select=id").id
        Send-Graph POST 'groups' @{ displayName = $siteName; mailNickname = $cfg.PilotSite.Split('/')[-1]; mailEnabled = $true; securityEnabled = $false; groupTypes = @('Unified'); visibility = 'Private'
            'owners@odata.bind' = @("$g/users/$me"); 'members@odata.bind' = @("$g/users/$me", "$g/users/$($x.id)") } } }
}
Invoke-Change 'Upload the two sample files' {
    Wait-For { $x = Find-Site; if (-not $x) { throw 'group not found yet' }
        $drive = (Read-Graph "groups/$($x.id)/drive?`$select=id").id
        $url = (Read-Graph "groups/$($x.id)/sites/root?`$select=webUrl").webUrl
        if ($url -ne $cfg.PilotSite) { throw "The site address is $url. Put that in PilotSite." }
        foreach ($f in Get-ChildItem (Join-Path (Split-Path $PSScriptRoot) 'samples') -File) {
            Invoke-MgGraphRequest -Method PUT -Uri "$g/drives/$drive/root:/$($f.Name):/content" -InputFilePath $f.FullName -ContentType 'text/plain' } }
}
