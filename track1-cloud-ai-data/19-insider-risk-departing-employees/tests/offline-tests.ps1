<#
.SYNOPSIS
    T1·19 · Runs the real scripts against a pretend tenant held in memory. Nothing leaves this computer.
.DESCRIPTION
    It proves the scripts' own logic: order, reruns, -WhatIf, the break-it and the clean-up. It does NOT prove Microsoft's services accept the
    calls. Only a live run does. The HR upload goes to a listener on localhost.
    Run it in a fresh window: it replaces cmdlets such as Connect-MgGraph for that session.
#>
$ErrorActionPreference = 'Stop'
$src  = Split-Path -Parent $PSScriptRoot
$work = Join-Path ([IO.Path]::GetTempPath()) "t119-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory $work | Out-Null
Copy-Item (Join-Path $src 'scripts') $work -Recurse
$s = Join-Path $work 'scripts'
# Start healthy, even while the live lab is part-way through the break-it. Only this temporary copy changes.
$cf = Join-Path $s 'config.psd1'; [IO.File]::WriteAllText($cf, ([IO.File]::ReadAllText($cf) -replace 'InHrFeed = \$false', 'InHrFeed = $true'), (New-Object Text.UTF8Encoding $true))
$port = Get-Random -Minimum 20000 -Maximum 40000
$tid = '11111111-1111-1111-1111-111111111111'
@"
@{ TenantId = '$tid'; UpnSuffix = 'lab.example'; OperatorUpn = 'admin@lab.example'; SharePointName = 'lab'; SampleFiles = 3; HrConnectorJobId = '22222222-2222-2222-2222-222222222222' }
"@ | Set-Content (Join-Path $s 'config.local.psd1') -Encoding UTF8
$up = Join-Path $s 'upload-hr.ps1'
$t = [IO.File]::ReadAllText($up)
if ($t -notmatch 'https://webhook\.ingestion\.office\.com') { throw 'upload address not found' }
[IO.File]::WriteAllText($up, $t.Replace('https://webhook.ingestion.office.com', "http://localhost:$port"), (New-Object Text.UTF8Encoding $true))

# ── The pretend tenant ───────────────────────────────────────────────────────
$global:T = @{ n = 0; writes = 0; users = @(); groups = @(); applications = @(); servicePrincipals = @(); ca = @(); cases = @(); files = @(); subs = @{}; dlp = @(); rules = @(); audit = @(); roles = @{ InsiderRiskManagement = @(); eDiscoveryManager = @() } }
$global:T.users += [pscustomobject]@{ id = 'u0'; userPrincipalName = 'admin@lab.example'; displayName = 'Admin'; assignedLicenses = @() }
$global:Tid = $tid
function global:New-Id { $global:T.n++; "id$($global:T.n)" }
function global:Connect-MgGraph { param($TenantId, $Scopes, [switch] $NoWelcome) }
function global:Disconnect-MgGraph { }
function global:Get-MgContext { [pscustomobject]@{ TenantId = $global:Tid; Account = 'admin@lab.example' } }
function global:Invoke-MgGraphRequest {
    param($Method, $Uri, $OutputType, $Body, $ContentType)
    if ($global:NoGraph) { throw 'Authentication needed. Please call Connect-MgGraph.' }
    $p = [uri]::UnescapeDataString(($Uri -replace '^https://graph\.microsoft\.com/v1\.0/', '')); $path, $qs = $p -split '\?', 2
    $b = if ($ContentType -eq 'application/json') { $Body | ConvertFrom-Json }
    if ($Method -ne 'GET') { $global:T.writes++ }
    $list = { param($x) [pscustomobject]@{ value = @($x) } }
    $key = switch -Regex ($path) { '^identity/conditionalAccess/policies' { 'ca' } '^security/cases/ediscoveryCases' { 'cases' } '^(users|groups|applications|servicePrincipals)' { $Matches[1] } default { $path } }
    $rest = $path -replace '^(identity/conditionalAccess/policies|security/cases/ediscoveryCases|users|groups|applications|servicePrincipals)/?', ''
    if ($path -eq 'subscribedSkus') { return & $list ([pscustomobject]@{ skuPartNumber = 'SPE_E5'; skuId = 'sku5'; capabilityStatus = 'Enabled'; consumedUnits = 0; prepaidUnits = [pscustomobject]@{ enabled = 25 } }) }
    if ($path -match '^groups/[^/]+/drive$') { return [pscustomobject]@{ id = 'd1' } }
    if ($path -match '^groups/[^/]+/sites/root$') { return [pscustomobject]@{ webUrl = 'https://lab.sharepoint.com/sites/t119formulations' } }
    if ($path -match '^drives/d1/root/children$') { return & $list ($global:T.files | ForEach-Object { [pscustomobject]@{ name = $_ } }) }
    if ($path -match '^drives/d1/root:/(.+):/content$') { $global:T.files += $Matches[1]; return }
    if (-not $rest) {
        if ($Method -eq 'GET') {
            $x = $global:T[$key]
            if ($qs -match "\`$filter=(\w+) eq '([^']*)'") { $f = $Matches[1]; $v = $Matches[2]; $x = @($x | Where-Object { $_.$f -eq $v }) }
            return & $list $x
        }
        $b | Add-Member id (New-Id) -Force
        if ($key -eq 'applications') { $b | Add-Member appId (New-Id) -Force; $b | Add-Member passwordCredentials @() -Force }
        if ($key -eq 'servicePrincipals') { $b | Add-Member displayName ($global:T.applications | Where-Object appId -eq $b.appId).displayName -Force }
        if ($key -eq 'users') { $b | Add-Member assignedLicenses @() -Force }
        $global:T[$key] += $b; return $b
    }
    $id, $sub = $rest -split '/', 2
    $o = $global:T[$key] | Where-Object { $_.id -eq $id }
    if (-not $o) { throw "404 NotFound $path" }
    if (-not $sub) {
        if ($Method -eq 'DELETE') { $global:T[$key] = @($global:T[$key] | Where-Object { $_.id -ne $id }) } elseif ($Method -eq 'PATCH') { foreach ($q in $b.PSObject.Properties) { $o.($q.Name) = $q.Value } }
        return
    }
    if ($sub -eq 'assignLicense') { $o.assignedLicenses = @($b.addLicenses); return }
    if ($sub -eq 'addPassword') { $k = [pscustomobject]@{ keyId = New-Id; secretText = 'pretend' }; $o.passwordCredentials = @($k); return $k }
    if ($sub -eq 'removePassword') { $o.passwordCredentials = @($o.passwordCredentials | Where-Object { $_.keyId -ne $b.keyId }); return }
    if ($sub -like '*estimateStatistics') { return }
    # eDiscovery children
    $full = "$id/$sub"
    if ($Method -eq 'DELETE') { $parent = $full -replace '/[^/]+$', ''; $gone = $full -replace '^.*/', ''; $global:T.subs[$parent] = @($global:T.subs[$parent] | Where-Object { $_.id -ne $gone }); return }
    if ($Method -eq 'GET') { return & $list @($global:T.subs[$full] | Where-Object { $_ }) }
    $b | Add-Member id (New-Id) -Force
    if ($sub -eq 'legalHolds') { $b | Add-Member isEnabled $true; $b | Add-Member status 'pending'; $b | Add-Member errors @() }
    $global:T.subs[$full] = @($global:T.subs[$full] | Where-Object { $_ }) + $b; return $b
}
function global:Connect-ExchangeOnline { throw 'should not be called: Get-LabAdminAuditLogConfig exists' }
function global:Connect-IPPSSession { }
# The scripts start the Purview half as its own process. Here it runs in this one, so it sees the pretend tenant.
function global:powershell.exe {
    $i = [array]::IndexOf($args, '-File'); $h = @{ Do = $args[[array]::IndexOf($args, '-Do') + 1] }
    foreach ($s in 'WhatIf', 'Enforce') { if ($args -contains "-$s") { $h[$s] = $true } }
    $global:NoGraph = $true      # the real process has no Graph sign-in, so any Graph call in it must fail here too
    try { & $args[$i + 1] @h } finally { $global:NoGraph = $false }
}
function global:Disconnect-ExchangeOnline { param([switch] $Confirm) }
function global:Get-ConnectionInformation { [pscustomobject]@{ IsEopSession = $true; State = 'Connected'; TenantID = $global:Tid } }
function global:Get-LabAdminAuditLogConfig { [pscustomobject]@{ UnifiedAuditLogIngestionEnabled = $true } }
function global:Get-RoleGroup { $global:T.roles.Keys | ForEach-Object { [pscustomobject]@{ Name = $_; DisplayName = $_ } } }
function global:Get-RoleGroupMember { param($Identity) $global:T.roles[$Identity] | ForEach-Object { [pscustomobject]@{ Name = 'Lab Admin'; Alias = $_ } } }
function global:Add-RoleGroupMember { param($Identity, $Member) if ($global:T.roles[$Identity] -contains $Member) { throw 'MemberAlreadyExistsException' }; $global:T.writes++; $global:T.roles[$Identity] += $Member }
function global:Remove-RoleGroupMember { param($Identity, $Member, [switch] $Confirm) $global:T.writes++; $global:T.roles[$Identity] = @() }
function global:Get-DlpCompliancePolicy { $global:T.dlp }
function global:New-DlpCompliancePolicy { param($Name, $ExchangeLocation, $TeamsLocation, $Mode) $global:T.writes++; $global:T.dlp += [pscustomobject]@{ Name = $Name; Mode = $Mode } }
function global:Remove-DlpCompliancePolicy { param($Identity, [switch] $Confirm) $global:T.writes++; $global:T.dlp = @(); $global:T.rules = @() }
function global:Get-DlpComplianceRule { $global:T.rules }
function global:New-DlpComplianceRule { param($Policy, $Name, $AccessScope, $ReportSeverityLevel, $SharedByIRMUserRisk, $BlockAccess, $BlockAccessScope) if ($BlockAccessScope -eq 'PerUser') { throw "Missing parameter: 'NotifyUser'" }; $global:T.writes++; $global:T.rules += [pscustomobject]@{ Name = $Name; SharedByIRMUserRisk = $SharedByIRMUserRisk; BlockAccess = $BlockAccess } }
function global:Get-UnifiedAuditLogRetentionPolicy { $global:T.audit }
function global:New-UnifiedAuditLogRetentionPolicy { param($Name, $Description, $RecordTypes, $RetentionDuration, $Priority) $global:T.writes++; $global:T.audit += [pscustomobject]@{ Name = $Name; RecordTypes = $RecordTypes; RetentionDuration = $RetentionDuration } }
function global:Remove-UnifiedAuditLogRetentionPolicy { param($Identity, [switch] $Confirm) $global:T.writes++; $global:T.audit = @() }
function global:Invoke-RestMethod { [pscustomobject]@{ access_token = 'pretend' } }
function global:Start-Sleep { }
$global:Pages = 0
function global:Search-LabUnifiedAuditLog { [CmdletBinding()] param($StartDate, $EndDate, $UserIds, $Operations, $SessionId, $SessionCommand, $ResultSize)
    if ($global:AuditRefused) { Write-Warning "Failed to process request via Sync Search mode, Reason: Bad Request."; return }
    $global:Pages++; if ($global:Pages -le 2) { 1..3 | ForEach-Object { [pscustomobject]@{ Identity = "e$_"; CreationDate = [DateTime]::UtcNow; Operations = 'FileDownloaded'; UserIds = $UserIds; AuditData = '{}' } } } }

# ── The localhost listener ───────────────────────────────────────────────────
$inbox = Join-Path $work 'inbox.txt'
$job = Start-Job -ArgumentList $port, $inbox -ScriptBlock { param($port, $inbox)
    $l = New-Object Net.HttpListener; $l.Prefixes.Add("http://localhost:$port/"); $l.Start(); 'ready'
    while ($true) { $c = $l.GetContext(); $r = New-Object IO.StreamReader $c.Request.InputStream; Add-Content $inbox ("URL " + $c.Request.RawUrl + "`n" + $r.ReadToEnd()); $c.Response.StatusCode = 200; $c.Response.Close() } }
for ($i = 0; $i -lt 100 -and -not (Receive-Job $job -Keep); $i++) { [Threading.Thread]::Sleep(200) }

$script:fails = 0
function Check { param([string] $Name, $Ok) if ($Ok) { "PASS  $Name" } else { $script:fails++; "FAIL  $Name" } }
function Run { param([string] $File, [hashtable] $With = @{}) $global:LASTEXITCODE = 0; $o = & (Join-Path $s $File) @With 6>&1 3>&1 | Out-String; return $o }
try {
    $w = $global:T.writes; $null = Run 'plant-before.ps1' @{ WhatIf = $true }; $null = Run 'deploy.ps1' @{ WhatIf = $true }
    Check '-WhatIf on plant and deploy writes nothing' ($global:T.writes -eq $w -and -not (Test-Path (Join-Path $work 'state\hr-roster.csv')))
    $null = Run 'plant-before.ps1'
    Check 'plant: 2 leavers, 2 groups, sample files, licences' (@($global:T.users).Count -eq 3 -and @($global:T.groups).Count -eq 2 -and @($global:T.files).Count -eq 3 -and @($global:T.users | Where-Object { @($_.assignedLicenses).Count }).Count -eq 2)
    $o = Run 'verify.ps1'; Check 'verify before the build exits 1' ($LASTEXITCODE -eq 1); ($o -split "`n" | Where-Object { $_ -match '\d+ PASS' }).Trim()
    $null = Run 'deploy.ps1'
    $roster = Get-Content (Join-Path $work 'state\hr-roster.csv') -Raw
    $w = $global:T.writes; $null = Run 'deploy.ps1'; $null = Run 'plant-before.ps1'
    Check 'second run changes nothing, and HR dates stay put' ($global:T.writes -eq $w -and $roster -eq (Get-Content (Join-Path $work 'state\hr-roster.csv') -Raw))
    Check 'safe by default: simulation and report-only' ($global:T.dlp[0].Mode -eq 'TestWithoutNotifications' -and $global:T.ca[0].state -eq 'enabledForReportingButNotEnforced')

    # The break-it, exactly as break-it.md says: one word on the colleague's line
    $cfgFile = Join-Path $s 'config.psd1'; $good = [IO.File]::ReadAllText($cfgFile)
    $lines = $good -split "`r?`n"; $hits = 0
    $broken = ($lines | ForEach-Object { if ($_ -match "Alias = 't119\.colleague'" -and $_ -match 'InHrFeed = \$true') { $hits++; $_ -replace 'InHrFeed = \$true', 'InHrFeed = $false' } else { $_ } }) -join "`r`n"
    Check 'the break-it is exactly one line' ($hits -eq 1)
    [IO.File]::WriteAllText($cfgFile, $broken, (New-Object Text.UTF8Encoding $true))
    $null = Run 'upload-hr.ps1'
    $got = Get-Content $inbox -Raw
    Check 'upload: right job ID, chemist sent, colleague not' ($got -match 'jobid=22222222' -and $got -match 't119\.chemist@' -and $got -notmatch 't119\.colleague@')
    Check 'upload: plain CSV, no quotes, no hidden marker' ([IO.File]::ReadAllBytes((Join-Path $work 'state\hr-feed.csv'))[0] -eq [byte][char]'U' -and [IO.File]::ReadAllText((Join-Path $work 'state\hr-feed.csv')) -notmatch '"')
    Check 'upload: the secret is deleted afterwards' (@($global:T.applications[0].passwordCredentials).Count -eq 0)
    $o = Run 'verify.ps1'; $sum = ($o -split "`n" | Where-Object { $_ -match '\d+ PASS' }).Trim(); $sum
    Check 'broken: exactly 1 FAIL, and it names the colleague' ($sum -match ' 1 FAIL' -and $o -match '1 of 2, missing: t119\.colleague' -and $LASTEXITCODE -eq 1)

    [IO.File]::WriteAllText($cfgFile, $good, (New-Object Text.UTF8Encoding $true))
    $null = Run 'upload-hr.ps1'
    $w = $global:T.writes; $null = Run 'open-case.ps1' @{ WhatIf = $true }
    Check '-WhatIf on open-case writes nothing' ($global:T.writes -eq $w)
    $null = Run 'open-case.ps1'; $k = @($global:T.subs.Keys).Count; $n = @($global:T.subs.Values | ForEach-Object { $_ }).Count
    $null = Run 'open-case.ps1'; Check 'open-case twice: one case, no duplicates' (@($global:T.cases).Count -eq 1 -and $k -eq @($global:T.subs.Keys).Count -and $n -eq @($global:T.subs.Values | ForEach-Object { $_ }).Count)
    $o = Run 'verify.ps1'; $sum = ($o -split "`n" | Where-Object { $_ -match '\d+ PASS' }).Trim(); $sum
    Check 'restored: 0 FAIL, exit 0' ($sum -match ' 0 FAIL' -and $LASTEXITCODE -eq 0)
    if ($LASTEXITCODE) { $o }

    $o = Run 'search-audit.ps1' @{ Alias = 't119.chemist' }; Check 'audit search: reads every page, drops repeats' ($o -match ': 3 events' -and $global:Pages -eq 3)
    $global:AuditRefused = $true; $said = ''
    try { $null = Run 'search-audit.ps1' @{ Alias = 't119.chemist' } 3>$null } catch { $said = "$_" }
    $global:AuditRefused = $false; Check 'audit search: a refused search stops, never reads as zero' ($said -match 'NOT a zero')

    # File checks
    $cfg = @{}; . (Join-Path $s 'common.ps1')
    $day = { param($d) [DateTime]::UtcNow.AddDays($d).ToString('yyyy-MM-ddTHH:mm:ss.ffffffZ') }
    $ok = [pscustomobject]@{ UserPrincipalName = 'a@b.example'; ResignationDate = & $day -1; LastWorkingDate = & $day 28 }
    $far = [pscustomobject]@{ UserPrincipalName = 'a@b.example'; ResignationDate = & $day -1; LastWorkingDate = & $day 400 }
    $uk = [pscustomobject]@{ UserPrincipalName = 'a@b.example'; ResignationDate = '30/12/2026'; LastWorkingDate = & $day 28 }
    Check 'file check: good row passes' (@(Test-HrRows $ok).Count -eq 0)
    Check 'file check: refuses a last day over a year away, a UK-style date, and 501 rows' (@(Test-HrRows $far).Count -eq 1 -and @(Test-HrRows $uk).Count -eq 1 -and @(Test-HrRows (@($ok) * 501)).Count -eq 1)

    $w = $global:T.writes; $null = Run 'teardown.ps1' @{ WhatIf = $true }; Check '-WhatIf on teardown writes nothing' ($global:T.writes -eq $w)
    $null = Run 'teardown.ps1' @{ Confirm = $false }
    Check 'teardown leaves only the admin' (@($global:T.users).Count -eq 1 -and -not (@($global:T.groups) + @($global:T.applications) + @($global:T.ca) + @($global:T.cases) + @($global:T.dlp) + @($global:T.audit)).Count -and -not @($global:T.roles.Values | ForEach-Object { $_ }).Count)
} finally { Stop-Job $job; Remove-Job $job -Force; Remove-Item $work -Recurse -Force }
"offline test failures: $script:fails"
if ($script:fails) { exit 1 }
