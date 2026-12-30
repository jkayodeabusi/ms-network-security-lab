<#
.SYNOPSIS
    T1·22 · Runs deploy, verify, break-it, restore and teardown against a fake tenant held in memory. No sign-in, no network.
    It proves the logic of the scripts. It does NOT prove that Microsoft accepts the calls: only a live run does.
#>
$ErrorActionPreference = 'Stop'
$work = Join-Path ([System.IO.Path]::GetTempPath()) "t122-mock-$PID"
New-Item -ItemType Directory -Path $work | Out-Null
Copy-Item (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts') $work -Recurse
$s = Join-Path $work 'scripts'
"@{ TenantId = '11111111-1111-1111-1111-111111111111'; UpnSuffix = 'lab.example'; OperatorUpn = 'admin@lab.example' }" | Set-Content (Join-Path $s 'config.local.psd1') -Encoding UTF8

$global:T = @{ AntiPhishPolicy = @(); AntiPhishRule = @(); SafeLinksPolicy = @(); SafeLinksRule = @(); SafeAttachmentPolicy = @(); SafeAttachmentRule = @(); Group = @(); Users = @{}; Sims = @(); Ca = @(); Eop = @(); Atp = @()
    Sharing = 'externalUserAndGuestSharing'; Invites = 'everyone'; SafeFiles = $false; Writes = 0; LastSim = $null }
function global:New-Obj { param($Kind, $H) $global:T.Writes++; $global:T[$Kind] = @($global:T[$Kind]) + [pscustomobject]$H }
foreach ($k in 'AntiPhishPolicy', 'AntiPhishRule', 'SafeLinksPolicy', 'SafeLinksRule', 'SafeAttachmentPolicy', 'SafeAttachmentRule') {
    # Splatted parameters arrive in $args as -Name:, value pairs, so the fakes accept anything.
    $code = @"
function global:Get-$k { `$global:T['$k'] }
function global:New-$k { `$h = ConvertTo-Hash `$args; if ('$k' -like '*Rule') { `$h.State = 'Enabled'; `$h.SentToMemberOf = @(`$h.SentToMemberOf) }; New-Obj '$k' `$h }
function global:Set-$k { `$h = ConvertTo-Hash `$args; `$global:T.Writes++; `$o = `$global:T['$k'] | Where-Object Name -eq `$h.Identity; if (-not `$o) { throw 'not found' }; `$h.Remove('Identity'); foreach (`$n in `$h.Keys) { `$o | Add-Member -NotePropertyName `$n -NotePropertyValue `$h[`$n] -Force } }
function global:Remove-$k { `$h = ConvertTo-Hash `$args; `$global:T.Writes++; `$global:T['$k'] = @(`$global:T['$k'] | Where-Object Name -ne `$h.Identity) }
"@
    Invoke-Expression $code
}
function global:ConvertTo-Hash { param($A) $h = @{}; for ($i = 0; $i -lt $A.Count; $i++) { $n = "$($A[$i])"; if ($n -match '^-(\w+):?$') { $key = $Matches[1]; if ($key -eq 'Confirm') { if ($n -notlike '*:') { continue }; $i++; continue }; $i++; $h[$key] = $A[$i] } }; return $h }
function global:Connect-ExchangeOnline { }
function global:Disconnect-ExchangeOnline { }
function global:Get-ConnectionInformation { [pscustomobject]@{ State = 'Connected'; TenantID = '11111111-1111-1111-1111-111111111111' } }
# The scripts start mail-part.ps1 in a second PowerShell. Here it runs in this one, so it sees the same fake tenant.
function global:powershell.exe { $global:LASTEXITCODE = 0; $p = @{ Do = $args[4] }; foreach ($f in 'WhatIf', 'Enforce', 'EmailOnly') { if ($args -contains "-$f") { $p[$f] = $true } }; & $args[2] @p }
function global:Connect-MgGraph { }
function global:Get-MgContext { [pscustomobject]@{ TenantId = '11111111-1111-1111-1111-111111111111'; Account = 'admin@lab.example' } }
function global:Get-Mailbox { [CmdletBinding()] param($Identity) if ($global:T.Users[$Identity]) { [pscustomobject]@{ Name = $Identity } } else { throw "The object '$Identity' couldn't be found." } }
function global:Get-DistributionGroup { $global:T.Group }
function global:New-DistributionGroup { $h = ConvertTo-Hash $args; $h.ExternalDirectoryObjectId = 'gid-' + $h.Alias; New-Obj 'Group' $h }
function global:Remove-DistributionGroup { $h = ConvertTo-Hash $args; $global:T.Writes++; $global:T.Group = @($global:T.Group | Where-Object PrimarySmtpAddress -ne $h.Identity) }
function global:Get-EOPProtectionPolicyRule { $global:T.Eop }
function global:Get-ATPProtectionPolicyRule { $global:T.Atp }
function global:Disable-EOPProtectionPolicyRule { $global:T.Writes++; $global:T.Eop[0].State = 'Disabled' }
function global:Disable-ATPProtectionPolicyRule { $global:T.Writes++; $global:T.Atp[0].State = 'Disabled' }
function global:Get-AtpPolicyForO365 { [pscustomobject]@{ EnableATPForSPOTeamsODB = $global:T.SafeFiles } }
function global:Set-AtpPolicyForO365 { param($EnableATPForSPOTeamsODB) $global:T.Writes++; $global:T.SafeFiles = $EnableATPForSPOTeamsODB }
function global:Invoke-MgGraphRequest {
    param($Method, $Uri, $OutputType, $Body, $ContentType)
    $p = $Uri -replace '^https://graph.microsoft.com/v1.0/', ''; $b = if ($Body) { $Body | ConvertFrom-Json }
    if ($Method -ne 'GET') { $global:T.Writes++ }
    $page = { param($v) [pscustomobject]@{ value = @($v) } }
    switch -Regex ("$Method $p") {
        '^GET subscribedSkus' { return & $page ([pscustomobject]@{ skuPartNumber = 'SPE_E5'; skuId = 'sku1'; consumedUnits = 1; prepaidUnits = [pscustomobject]@{ enabled = 25 } }) }
        '^GET users/([^?]+)' { $u = $global:T.Users[[uri]::UnescapeDataString($Matches[1])]; if (-not $u) { throw '404 NotFound' }; return $u }
        '^POST users$' { $u = [pscustomobject]@{ id = $b.userPrincipalName; userPrincipalName = $b.userPrincipalName; displayName = $b.displayName; assignedLicenses = @() }; $global:T.Users[$b.userPrincipalName] = $u; return $u }
        '^POST users/(.+)/assignLicense' { $global:T.Users[$Matches[1]].assignedLicenses = @([pscustomobject]@{ skuId = 'sku1' }); return }
        '^DELETE users/(.+)' { $global:T.Users.Remove($Matches[1]); return }
        '^GET security/attackSimulation/payloads' { return & $page @([pscustomobject]@{ id = 'p0'; displayName = 'Outstanding Invoice'; status = 'ready'; technique = 'credentialHarvesting'; theme = 'invoice'; language = 'sv' }, [pscustomobject]@{ id = 'p1'; displayName = 'Outstanding Invoice'; status = 'ready'; technique = 'credentialHarvesting'; theme = 'invoice'; language = 'en' }) }
        '^GET security/attackSimulation/(login|landing)Pages' { $n = $Matches[1]; return & $page @([pscustomobject]@{ id = "$n-pt"; displayName = 'GitHub login page'; status = 'ready'; language = 'pt-br' }, [pscustomobject]@{ id = $n; displayName = 'Microsoft page'; status = 'ready'; language = 'en-us' }) }
        '^GET security/attackSimulation/simulations' { return & $page $global:T.Sims }
        '^POST security/attackSimulation/simulations' { $global:T.LastSim = $b; $global:T.Sims = @([pscustomobject]@{ id = 's1'; displayName = $b.displayName; status = $b.status }); return }
        '^DELETE security/attackSimulation' { $global:T.Sims = @(); return }
        '^GET admin/sharepoint' { return [pscustomobject]@{ sharingCapability = $global:T.Sharing } }
        '^PATCH admin/sharepoint' { $global:T.Sharing = $b.sharingCapability; return }
        '^GET policies/authorizationPolicy' { return [pscustomobject]@{ allowInvitesFrom = $global:T.Invites } }
        '^PATCH policies/authorizationPolicy' { $global:T.Invites = $b.allowInvitesFrom; return }
        '^GET identity/conditionalAccess' { return & $page $global:T.Ca }
        '^POST identity/conditionalAccess' { $b | Add-Member id 'ca1'; $global:T.Ca = @($b); return $b }
        '^DELETE identity/conditionalAccess' { $global:T.Ca = @(); return }
    }
    throw "mock: no answer for $Method $p"
}

$script:bad = 0
function Assert { param([string] $What, $Ok) if ($Ok) { Write-Host "OK    $What" } else { $script:bad++; Write-Host "WRONG $What" } }
function Get-Verify { $out = & (Join-Path $s 'verify.ps1') 6>&1 | ForEach-Object { "$_" }; $script:lines = $out; return "$($out[-1])".Trim() }
function Run { param([string] $File, [hashtable] $P = @{}) & (Join-Path $s $File) @P 6>&1 3>&1 | Out-Null }

try {
    Run 'deploy.ps1' @{ WhatIf = $true; Enforce = $true; LaunchSimulation = $true }
    Assert '-WhatIf writes nothing' ($global:T.Writes -eq 0)
    Run 'deploy.ps1'
    Assert 'without -Enforce the tenant-wide settings stay as they were' ($global:T.Sharing -eq 'externalUserAndGuestSharing' -and $global:T.Invites -eq 'everyone' -and -not $global:T.SafeFiles)
    Assert 'without -LaunchSimulation no mail is sent' ($global:T.Sims.Count -eq 0)
    foreach ($h in 'Eop', 'Atp') { $global:T[$h] = @([pscustomobject]@{ Name = 'Standard Preset Security Policy'; State = 'Enabled'; SentTo = $null; SentToMemberOf = @('t122.officestaff@lab.example'); RecipientDomainIs = $null; ExceptIfSentToMemberOf = $null }) }
    Run 'deploy.ps1' @{ Enforce = $true; LaunchSimulation = $true }
    $w = $global:T.Writes; $v = Get-Verify; Write-Host "      after:   $v"
    Assert 'after deploy: 0 FAIL' ($v -match ' 0 FAIL')
    Assert 'verify writes nothing' ($global:T.Writes -eq $w)
    Assert 'the simulation goes to the two finance mailboxes only, with the English invoice payload and sign-in page' (@($global:T.LastSim.includedAccountTarget.accountTargetEmails).Count -eq 2 -and $global:T.LastSim.'payload@odata.bind' -like '*/payloads/p1' -and $global:T.LastSim.'loginPage@odata.bind' -like '*/loginPages/login')
    Assert 'Conditional Access is report-only and scoped to one group' ($global:T.Ca[0].state -eq 'enabledForReportingButNotEnforced' -and @($global:T.Ca[0].conditions.users.includeGroups).Count -eq 1)
    $groups = $global:T.Group.Count; $users = $global:T.Users.Count; Run 'deploy.ps1' @{ Enforce = $true; LaunchSimulation = $true }
    Assert 'a second deploy makes no duplicates' ($global:T.Group.Count -eq $groups -and $global:T.Users.Count -eq $users -and $global:T.AntiPhishPolicy.Count -eq 1 -and $global:T.Ca.Count -eq 1)

    $c = Join-Path $s 'config.psd1'; $text = Get-Content $c -Raw -Encoding UTF8
    $text.Replace('ProtectCfo = $true', 'ProtectCfo = $false') | Set-Content $c -Encoding UTF8
    Run 'deploy.ps1' @{ EmailOnly = $true }; $v = Get-Verify; Write-Host "      broken:  $v"
    Assert 'break-it: exactly 1 FAIL, on the CFO line' ($v -match ' 1 FAIL' -and @($script:lines -match 'FAIL .*CFO').Count -eq 1)
    $text | Set-Content $c -Encoding UTF8
    Run 'deploy.ps1' @{ EmailOnly = $true }; $v = Get-Verify; Write-Host "      restore: $v"
    Assert 'restore: 0 FAIL' ($v -match ' 0 FAIL')

    $global:T.Eop[0].SentToMemberOf = $null; $global:T.Atp[0].SentToMemberOf = $null; $null = Get-Verify
    Assert 'a preset for everyone is caught, because it would cancel the CFO policy' (@($script:lines -match 'FAIL .*finance desk \(a preset').Count -eq 1)
    foreach ($h in 'Eop', 'Atp') { $global:T[$h][0].SentToMemberOf = @('t122.officestaff@lab.example') }

    $global:T.Sims[0].status = 'running'; Run 'teardown.ps1'
    Assert 'teardown leaves a running simulation, and still removes the rest' ($global:T.Sims.Count -eq 1 -and $global:T.Users.Count -eq 0 -and $global:T.AntiPhishPolicy.Count -eq 0)
    $global:T.Sims[0].status = 'canceled'; Run 'teardown.ps1'
    Assert 'teardown removes every lab object' ($global:T.Users.Count -eq 0 -and $global:T.Group.Count -eq 0 -and $global:T.AntiPhishPolicy.Count + $global:T.AntiPhishRule.Count + $global:T.SafeLinksPolicy.Count + $global:T.SafeLinksRule.Count + $global:T.SafeAttachmentPolicy.Count + $global:T.SafeAttachmentRule.Count + $global:T.Ca.Count + $global:T.Sims.Count -eq 0)
    Assert 'teardown puts the tenant-wide settings back' ($global:T.Sharing -eq 'externalUserAndGuestSharing' -and $global:T.Invites -eq 'everyone' -and -not $global:T.SafeFiles)
    Assert 'teardown turns the lab preset off' ($global:T.Eop[0].State -eq 'Disabled' -and $global:T.Atp[0].State -eq 'Disabled')

    & (Join-Path $s 'make-sample-log.ps1') 6>&1 | Out-Null
    $csv = @(Import-Csv (Join-Path $work 'state/sample-traffic.csv'))
    Assert 'sample log: 1500 rows, 20 apps, all in the last 90 days' ($csv.Count -eq 1500 -and @($csv.URL | Sort-Object -Unique).Count -eq 20 -and @($csv | Where-Object { [datetime]$_.Timestamp -lt (Get-Date).AddDays(-90) }).Count -eq 0)
} finally { Remove-Item $work -Recurse -Force }
Write-Host "mock failures: $script:bad"
if ($script:bad) { exit 1 }
