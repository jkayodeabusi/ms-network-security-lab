<#
.SYNOPSIS
    T1·21 · Runs the real scripts against stand-in cmdlets held in memory. No sign-in, no tenant.
    It proves the scripts' logic. It does NOT prove that Microsoft's service accepts the calls: only a live run does.
.PARAMETER SyntaxDir
    Optional: a folder with Microsoft's reference pages saved as <cmdlet>.md. Every SharePoint parameter we use is checked against them.
#>
param([string] $SyntaxDir)
$ErrorActionPreference = 'Stop'
$work = Join-Path ([IO.Path]::GetTempPath()) "t121-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $work | Out-Null
foreach ($d in 'scripts', 'samples') { Copy-Item (Join-Path $PSScriptRoot "..\$d") $work -Recurse }
$s = Join-Path $work 'scripts'; $st = Join-Path $work 'state'
$tid = [guid]::NewGuid().ToString()
function Set-Local { param([string] $More = '') "@{ TenantName='lab'; TenantId='$tid'; OperatorUpn='admin@lab.test'; PilotUser='pilot@lab.test'; $More }" | Set-Content (Join-Path $s 'config.local.psd1') }
Set-Local

$url = 'https://lab.sharepoint.com/sites/t1-21-people-team'; $other = 'https://lab.sharepoint.com/sites/other'
$every = "c:0-.f|rolemanager|spo-grid-all-users/$tid"
$global:Sites = @{}; $global:Users = @{}; $global:SG = @{}; $global:Used = @{}; $global:Graph = @{}; $global:Licensed = $false; $global:File = $false; $global:NetDown = $false
$global:Tenant = [pscustomobject]@{ ShowEveryoneExceptExternalUsersClaim = $true; EnableRestrictedAccessControl = $false }
$global:Me = 'admin@lab.test'; $global:Ctx = $tid
function global:Note { param($Cmd, $Bound) if (-not $global:Used[$Cmd]) { $global:Used[$Cmd] = @{} }; foreach ($k in $Bound.Keys) { $global:Used[$Cmd][$k] = 1 } }
function global:New-FakeSite { param($Url) $global:Sites[$Url] = [pscustomobject]@{ Url = $Url; SharingCapability = 'ExternalUserSharingOnly'; DefaultSharingLinkType = 'None'; RestrictContentOrgWideSearch = $false; RestrictedAccessControl = $false; RestrictedAccessControlGroups = @() }; $global:Users[$Url] = @{ 'c:0(.s|true' = [pscustomobject]@{ LoginName = 'true'; Groups = $null } }; $global:SG[$Url] = @() }
New-FakeSite $other
$global:Users[$other][$every] = [pscustomobject]@{ LoginName = ($every -split '\|')[-1]; Groups = @('Members') }
New-FakeSite 'https://lab.sharepoint.com/sites/locked'
New-FakeSite 'https://lab.sharepoint.com/sites/listed'
$global:Users['https://lab.sharepoint.com/sites/listed'][$every] = [pscustomobject]@{ LoginName = ($every -split '\|')[-1]; Groups = $null }
function global:Connect-SPOService { param($Url, [bool] $UseSystemBrowser) Note 'Connect-SPOService' $PSBoundParameters }
function global:Get-SPOSite { param($Identity, $Limit, [switch] $Detailed) Note 'Get-SPOSite' $PSBoundParameters; if ($Identity) { $global:Sites[$Identity] } else { $global:Sites.Values } }
function global:New-SPOSite { param($Url, $Title, $Owner, [long] $StorageQuota, $Template) Note 'New-SPOSite' $PSBoundParameters; New-FakeSite $Url }
function global:Set-SPOSite { param($Identity, $SharingCapability, $DefaultSharingLinkType, [bool] $RestrictContentOrgWideSearch, [bool] $RestrictedAccessControl, [guid[]] $RestrictedAccessControlGroups, [switch] $ClearRestrictedAccessControl)
    Note 'Set-SPOSite' $PSBoundParameters; $o = $global:Sites[$Identity]
    if (($PSBoundParameters.Keys -like 'Restrict*Access*') -and -not $global:Tenant.EnableRestrictedAccessControl) { throw 'not allowed in the tenant' }
    if ($ClearRestrictedAccessControl) { $o.RestrictedAccessControl = $false; $o.RestrictedAccessControlGroups = @(); return }
    foreach ($k in $PSBoundParameters.Keys) { if ($k -ne 'Identity') { $o.$k = $PSBoundParameters[$k] } } }
function global:Remove-SPOSite { param($Identity, [switch] $Confirm) Note 'Remove-SPOSite' $PSBoundParameters; $global:Sites.Remove($Identity); $global:Users.Remove($Identity) }
function global:Get-SPOUser { param($Site, $Limit) Note 'Get-SPOUser' $PSBoundParameters; if ($Site -like '*locked') { throw 'Access denied' }; $global:Users[$Site].Values }
function global:Add-SPOUser { param($Site, $LoginName, $Group) Note 'Add-SPOUser' $PSBoundParameters; if ($global:SG[$Site] -notcontains $Group) { throw 'no such group' }; $global:Users[$Site][$LoginName] = [pscustomobject]@{ LoginName = ($LoginName -split '\|')[-1]; Groups = @($Group) } }
function global:Remove-SPOUser { param($Site, $LoginName, $Group) Note 'Remove-SPOUser' $PSBoundParameters; if (-not $global:RemoveBroken) { $e = $global:Users[$Site][$LoginName]; $e.Groups = @($e.Groups | Where-Object { $Group -and $_ -ne $Group }) } }
function global:Get-SPOSiteGroup { param($Site) Note 'Get-SPOSiteGroup' $PSBoundParameters; $global:SG[$Site] | ForEach-Object { [pscustomobject]@{ Title = $_ } } }
function global:New-SPOSiteGroup { param($Site, $Group, $PermissionLevels) Note 'New-SPOSiteGroup' $PSBoundParameters; $global:SG[$Site] += $Group }
function global:Get-SPOTenant { $global:Tenant }
function global:Set-SPOTenant { param([bool] $ShowEveryoneExceptExternalUsersClaim, [bool] $EnableRestrictedAccessControl) Note 'Set-SPOTenant' $PSBoundParameters; foreach ($k in $PSBoundParameters.Keys) { $global:Tenant.$k = $PSBoundParameters[$k] } }
function global:Start-SPODataAccessGovernanceInsight { param($ReportEntity, $ReportType) Note 'Start-SPODataAccessGovernanceInsight' $PSBoundParameters; [pscustomobject]@{ Status = 'NotStarted' } }
function global:Connect-MgGraph { param($TenantId, $Scopes, $ContextScope, [switch] $NoWelcome, [switch] $UseDeviceCode) }
function global:Get-MgContext { [pscustomobject]@{ TenantId = $global:Ctx; Account = $global:Me } }
function global:Disconnect-MgGraph { }
function global:Test-PilotReads { $u = $global:Users['https://lab.sharepoint.com/sites/t1-21-people-team']; [bool]@($u.Values | Where-Object { $_.LoginName -like 'spo-grid-all-users*' -and @($_.Groups).Count }) -and -not $global:Sites['https://lab.sharepoint.com/sites/t1-21-people-team'].RestrictedAccessControl }
function global:Invoke-MgGraphRequest { param($Method, $Uri, $Body, $ContentType, $InputFilePath, $OutputFilePath)
    if ($global:NetDown) { throw 'The remote name could not be resolved' }
    switch -Regex ("$Method $Uri") {
        'GET .*/groups\?.*displayName eq ''(.+?)''' { $n = $Matches[1]; return @{ value = @($global:Graph.Values | Where-Object { $_.displayName -eq $n }) } }
        'GET .*/groups/([0-9a-f-]+)\?' { return $global:Graph[$Matches[1]] }
        'POST .*/groups$' { $x = @{ id = [guid]::NewGuid().ToString(); displayName = $Body.displayName }; $global:Graph[$x.id] = $x; return $x }
        'DELETE .*/groups/(.+)$' { $global:Graph.Remove($Matches[1]); return }
        'POST .*/assignLicense' { $global:Licensed = [bool]@(($Body | ConvertFrom-Json).addLicenses).Count; return }
        'subscribedSkus' { return @{ value = @(@{ skuPartNumber = 'SPE_E5'; skuId = 'e5' }, @{ skuPartNumber = 'Microsoft_365_Copilot'; skuId = 'cop' }) } }
        'PUT .*/content$' { if (-not (Test-Path $InputFilePath)) { throw 'no file' }; $global:File = $true; return }
        'GET .*/drive/root' { if (Test-PilotReads) { return @{ name = 'f' } }; throw 'Response status code does not indicate success: Forbidden' }
        'POST .*/search/query' { $h = if (Test-PilotReads) { @(@{ resource = @{ name = 'salary-review-2027.csv' } }) } else { @() }; return @{ value = @(@{ hitsContainers = @(@{ hits = $h }) }) } }
        'GET .*/sites/' { return @{ id = 'site-1' } }
        'UsageUserDetail' { 'x' | Set-Content $OutputFilePath; return }
        default { throw "unexpected call: $Method $Uri" }
    } }

$bad = 0; $global:RemoveBroken = $false
function IsOpen { param($Site) [bool]($Users[$Site][$every] -and @($Users[$Site][$every].Groups).Count) }
function Check { param([string] $What, $Ok) if ($Ok) { "OK    $What" } else { "FAIL  $What"; $script:bad++ } }
function Run { param([string] $File, [hashtable] $With = @{}) $global:LASTEXITCODE = 0; $e = ''; $o = @(try { & (Join-Path $s $File) @With *>&1 | ForEach-Object { "$_" } } catch { $e = "$_" }); [pscustomobject]@{ Text = ($o -join "`n"); Code = $LASTEXITCODE; Last = ($o | Select-Object -Last 1); Err = $e } }
function As { param($Who) $global:Me = "$Who@lab.test" }
try {
    $null = Run 'plant-site.ps1' @{ WhatIf = $true };  Check 'plant -WhatIf makes nothing' (-not $Sites[$url])
    $r = Run 'deploy.ps1';                             Check 'deploy before planting: stops' ($r.Err -match 'first')
    $r = Run 'plant-site.ps1';                         Check "plant-site opens the site to everyone $($r.Err)" (IsOpen $url)
    $r = Run 'plant-graph.ps1';                        Check "plant-graph: 2 groups and the file $($r.Err)" ($Graph.Count -eq 2 -and $File)
    $null = Run 'plant-graph.ps1'; $null = Run 'plant-site.ps1'; Check 'planting twice adds nothing' ($Graph.Count -eq 2 -and $Sites.Count -eq 4)
    $r = Run 'find-oversharing.ps1';                   Check "find: $($r.Last)" ($r.Last -match '4 sites · 2 open to everyone · 1 only listed · 1 could not')
    Check 'find never prints another site''s address' ($r.Text -notmatch 'sharepoint\.com')
    $r = Run 'replay.ps1';                             Check 'replay refuses the admin' ($r.Err -match 'wrong person')
    As 'pilot'; $r = Run 'replay.ps1';                 Check 'before: the pilot user is EXPOSED' ($r.Code -eq 1 -and $r.Text -match 'EXPOSED')
    $NetDown = $global:NetDown = $true; $r = Run 'replay.ps1'; $global:NetDown = $false; Check 'replay: a network error is not a "no"' ($r.Err)
    As 'admin'; $r = Run 'assign-licences.ps1';        Check 'gate: closed with no verify' ($r.Err -match 'GATE CLOSED')
    $r = Run 'verify.ps1';                             Check "verify before the fix: $($r.Last)" ($r.Code -eq 1)
    $r = Run 'assign-licences.ps1';                    Check 'gate: closed on a FAIL' ($r.Err -match 'FAIL')
    $null = Run 'deploy.ps1' @{ WhatIf = $true; Enforce = $true }; Check 'deploy -WhatIf changes nothing' ((IsOpen $url) -and $Tenant.ShowEveryoneExceptExternalUsersClaim)
    $global:RemoveBroken = $true; $r = Run 'deploy.ps1'; $global:RemoveBroken = $false; Check 'a removal that does nothing: deploy says so' ($r.Err -match 'did not work' -and $r.Text -notmatch 'everyone else is out')
    $r = Run 'deploy.ps1';                             Check 'deploy without -Enforce leaves the tenant alone' ($Tenant.ShowEveryoneExceptExternalUsersClaim -and -not $Tenant.EnableRestrictedAccessControl -and -not (IsOpen $url))
    Check 'deploy leaves the other site alone' (IsOpen $other)
    Check 'no licence: Step 4 says SKIPPED' ($r.Last -match 'SKIPPED')
    $r = Run 'verify.ps1';                             Check "verify after: $($r.Last)" ($r.Code -eq 0 -and $r.Last -match '5 PASS · 0 FAIL · 2 SKIP')
    As 'pilot'; $r = Run 'replay.ps1';                 Check 'after: the pilot user is not exposed' ($r.Code -eq 0); As 'admin'
    $r = Run 'assign-licences.ps1';                    Check 'gate opens, but no licence while EnableLicence is off' ($r.Text -match 'GATE OPEN' -and -not $Licensed)
    $f = Join-Path $st 'verify.json'; $j = Get-Content $f -Raw; $j -replace '("When":\s*)"[^"]+"', '$1"2026-01-01T00:00:00.0000000Z"' | Set-Content $f
    $r = Run 'assign-licences.ps1';                    Check 'gate: closed when the check is old' ($r.Err -match 'too old')

    Set-Local 'HasSam=$true; EnableLicence=$true'
    $r = Run 'deploy.ps1';                             Check 'SAM on, tenant not allowed: says so' ($r.Last -match '-Enforce')
    $null = Run 'deploy.ps1' @{ Enforce = $true }; $r = Run 'deploy.ps1' @{ Enforce = $true }; Check "SAM: both locks on $($r.Err)" ($Sites[$url].RestrictedAccessControl -and $Sites[$url].RestrictContentOrgWideSearch)
    $r = Run 'verify.ps1' @{ Enforced = $true };       Check "verify -Enforced: $($r.Last)" ($r.Code -eq 0 -and $r.Last -match '8 PASS · 0 FAIL · 0 SKIP')
    $r = Run 'assign-licences.ps1';                    Check "licence assigned through the gate $($r.Err)" $Licensed
    $r = Run 'find-oversharing.ps1' @{ Report = $true }; Check 'SAM report starts' ($r.Text -match 'NotStarted')

    $c = Join-Path $s 'config.psd1'; $good = [IO.File]::ReadAllText($c); $broken = $good.Replace('FixedFirst = $true ', 'FixedFirst = $false ')
    Check 'break-it is a one-line change' ($good -ne $broken)
    [IO.File]::WriteAllText($c, $broken, [Text.Encoding]::UTF8); $r = Run 'deploy.ps1'
    $r = Run 'verify.ps1' @{ Enforced = $true };       Check "break-it with SAM: $($r.Last)" ($r.Last -match ' 3 FAIL')
    $r = Run 'assign-licences.ps1';                    Check 'break-it: the gate is closed' ($r.Err -match 'GATE CLOSED')
    As 'pilot'; $r = Run 'replay.ps1';                 Check 'break-it: exposed again' ($r.Code -eq 1); As 'admin'
    Set-Local; $r = Run 'verify.ps1';                  Check "break-it without SAM: $($r.Last)" ($r.Last -match ' 1 FAIL'); Set-Local 'HasSam=$true'
    [IO.File]::WriteAllText($c, $good, [Text.Encoding]::UTF8); $null = Run 'deploy.ps1'
    $r = Run 'verify.ps1' @{ Enforced = $true };       Check "restore: $($r.Last)" ($r.Code -eq 0)
    $r = Run 'usage.ps1';                              Check 'usage saves to state' (Test-Path (Join-Path $st 'copilot-usage-D7.txt'))
    $global:Ctx = 'elsewhere'; $r = Run 'usage.ps1'; $global:Ctx = $tid; Check 'wrong tenant: stops' ($r.Err -match 'different tenant')

    $null = Run 'teardown.ps1' @{ WhatIf = $true };    Check 'teardown -WhatIf changes nothing' ($Sites[$url])
    $r = Run 'teardown.ps1' @{ Confirm = $false };     Check "teardown: site gone, tenant settings back $($r.Err)" (-not $Sites[$url] -and $Sites[$other] -and $Tenant.ShowEveryoneExceptExternalUsersClaim -and -not $Tenant.EnableRestrictedAccessControl)
    $Graph['keep'] = @{ id = 'keep'; displayName = 'Somebody else' }
    $r = Run 'teardown.ps1' @{ Groups = $true; Confirm = $false }; Check "teardown -Groups: licence off, only our groups gone $($r.Err)" (-not $Licensed -and $Graph.Count -eq 1)
    New-FakeSite $url; $r = Run 'teardown.ps1' @{ Confirm = $false }; Check 'teardown will not delete a site it did not make' ($r.Err -match 'did not create' -and $Sites[$url])
    Set-Local "SitePath='hr'"; $r = Run 'verify.ps1';  Check 'a site path outside the lab: stops' ($r.Err -match 't1-21-')
    if ($SyntaxDir) {
        foreach ($cmd in $Used.Keys) {
            $page = [IO.File]::ReadAllText((Join-Path $SyntaxDir "$($cmd.ToLower()).md"))
            $miss = @($Used[$cmd].Keys | Where-Object { $_ -ne 'Confirm' -and $page -notmatch "(?m)^### -$_\b" })
            Check "$cmd : $($Used[$cmd].Count) parameters are on Microsoft's page $($miss -join ', ')" (-not $miss.Count)
        }
    }
} finally { Remove-Item $work -Recurse -Force }
"`nfailures: $bad"; if ($bad) { exit 1 }
