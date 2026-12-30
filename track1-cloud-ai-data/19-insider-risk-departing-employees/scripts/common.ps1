# T1·19 · shared helpers, dot-sourced by every script in this folder.
# Entra, Conditional Access and eDiscovery go through Microsoft Graph. Audit and DLP go through ExchangeOnlineManagement.

$ErrorActionPreference = 'Stop'
$script:LabRoot   = Split-Path -Parent $PSScriptRoot
$script:StateDir  = Join-Path $script:LabRoot 'state'          # run-time outputs (git-ignored)
$script:Roster    = Join-Path $script:StateDir 'hr-roster.csv'      # what HR knows
$script:FeedFile  = Join-Path $script:StateDir 'hr-feed.csv'        # what HR sends to Purview
$script:Receipt   = Join-Path $script:StateDir 'hr-receipt.json'    # what Purview last accepted
$script:PurviewFile = Join-Path $script:StateDir 'purview.json'   # what purview-part.ps1 read back
$script:GroupName = 'Leavers'
$script:SiteName  = 'Formulations'
$script:AppName   = 'HR connector'
$script:DlpName   = 'Adaptive Protection for leavers'
$script:CaName    = 'Block people with elevated insider risk'
$script:AuditName = 'Keep AI and laptop records for a year'
$script:CaseName  = 'Departing chemist'
# Fixed IDs Microsoft publishes for the three insider risk levels (New-DlpComplianceRule, SharedByIRMUserRisk).
$script:RiskLevel = @{ Elevated = 'FCB9FA93-6269-4ACF-A756-832E79B36A2A'; Moderate = '797C4446-5C73-484F-8E58-0CCA08D6DF6C'; Minor = '75A4318B-94A2-4323-BA42-2CA6DB29AAFE' }

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    # Your real tenant values live in config.local.psd1 (git-ignored, never pushed). Any key in it overrides config.psd1.
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    foreach ($k in 'TenantId', 'UpnSuffix', 'OperatorUpn', 'SharePointName') {
        if ("$($cfg[$k])" -like 'YOUR-*') { throw "config: set $k in config.local.psd1 (dev tenant only)." }
    }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

function Connect-LabGraph {
    # Least privilege: each script names only the scopes it needs.
    param([Parameter(Mandatory)] $Config, [Parameter(Mandatory)] [string[]] $Scopes)
    Connect-MgGraph -TenantId $Config.TenantId -Scopes $Scopes -NoWelcome
    $ctx = Get-MgContext
    if ($ctx.TenantId -ne $Config.TenantId) { Disconnect-MgGraph | Out-Null; throw 'Signed in to a different tenant from the one in config. Stopped.' }
    if ($ctx.Account -ne $Config.OperatorUpn) { Disconnect-MgGraph | Out-Null; throw 'Signed in with a different account from OperatorUpn in config. Stopped.' }
}

function Connect-LabCompliance {
    # Two sessions. Exchange Online gets the prefix "Lab" because Get-AdminAuditLogConfig exists in both,
    # and the Security & Compliance copy always says auditing is off.
    # Never in the same session as Connect-LabGraph. See Invoke-PurviewPart.
    param([Parameter(Mandatory)] $Config)
    if (-not (Get-Command Get-LabAdminAuditLogConfig -ErrorAction SilentlyContinue)) {
        Connect-ExchangeOnline -UserPrincipalName $Config.OperatorUpn -Prefix Lab -CommandName Get-AdminAuditLogConfig, Search-UnifiedAuditLog -DisableWAM -ShowBanner:$false
    }
    if (-not @(Get-ConnectionInformation | Where-Object { $_.IsEopSession -and $_.State -eq 'Connected' }).Count) {
        Connect-IPPSSession -UserPrincipalName $Config.OperatorUpn -DisableWAM -ShowBanner:$false
    }
    $wrong = @(Get-ConnectionInformation | Where-Object { $_.State -eq 'Connected' -and "$($_.TenantID)" -ne $Config.TenantId })
    if ($wrong.Count) { Disconnect-ExchangeOnline -Confirm:$false; throw 'Signed in to a different tenant from the one in config. Stopped.' }
}

function Invoke-PurviewPart {
    # Graph and Exchange Online ship different versions of one sign-in library, and Windows PowerShell can load only one of them.
    # Seen live 2026-12-30 with 2.42.0 and 3.11.1. So the Purview half runs in its own PowerShell process.
    param([Parameter(Mandatory)] [ValidateSet('Deploy', 'Read', 'Remove')] [string] $Do, [switch] $Enforce)
    if (Test-Path $script:PurviewFile) { Remove-Item $script:PurviewFile -WhatIf:$false -Confirm:$false }   # never read an old answer
    $a = @('-NoProfile', '-File', (Join-Path $PSScriptRoot 'purview-part.ps1'), '-Do', $Do)
    if ($WhatIfPreference) { $a += '-WhatIf' }
    if ($Enforce) { $a += '-Enforce' }
    & powershell.exe @a | Out-Host
    if ($LASTEXITCODE) { throw "The Purview part ($Do) failed. Its message is above." }
    if ($Do -eq 'Read') { return Get-Content $script:PurviewFile -Raw | ConvertFrom-Json }
}

function Invoke-Graph {
    # One wrapper for every Graph call. Writes go through -WhatIf / ShouldProcess.
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)] [ValidateSet('GET', 'POST', 'PATCH', 'PUT', 'DELETE')] [string] $Method,
        [Parameter(Mandatory)] [string] $Path,
        $Body,
        [string] $What = $Path
    )
    $req = @{ Method = $Method; Uri = "https://graph.microsoft.com/$Path"; OutputType = 'PSObject' }
    if ($Body -is [string]) { $req.Body = $Body; $req.ContentType = 'text/plain' }
    elseif ($null -ne $Body) { $req.Body = ($Body | ConvertTo-Json -Depth 20); $req.ContentType = 'application/json' }
    if ($Method -ne 'GET' -and -not $PSCmdlet.ShouldProcess($What, $Method)) { return }
    try { return Invoke-MgGraphRequest @req }
    catch {
        $detail = if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $_.ErrorDetails.Message } else { $_.Exception.Message }
        throw "$Method $Path failed: $detail"
    }
}

function Get-GraphAll {
    # Follows @odata.nextLink, so a big tenant isn't cut off at the first page.
    param([Parameter(Mandatory)] [string] $Path)
    while ($Path) {
        $page = Invoke-Graph -Method GET -Path $Path
        foreach ($item in $page.value) { $item }
        $Path = if ($page.'@odata.nextLink') { $page.'@odata.nextLink' -replace '^https://graph\.microsoft\.com/', '' } else { $null }
    }
}

function Invoke-WithRetry {
    # A new object takes a moment to spread. Only "not found yet" errors are retried. Anything else stops at once.
    param([Parameter(Mandatory)] [scriptblock] $Do, [int] $Tries = 10, [int] $Seconds = 15, [string] $Match = 'not found|NotFound|does not exist|404')
    for ($i = 1; ; $i++) {
        try { return & $Do }
        catch {
            if ($i -ge $Tries -or "$_" -notmatch $Match) { throw }
            Write-Host "  Not ready yet. Retry $i in $Seconds s..."; Start-Sleep -Seconds $Seconds
        }
    }
}

function Get-LabName { param([Parameter(Mandatory)] [string] $Name) return "$($cfg.Prefix) $Name" }

function Select-One {
    # Two objects with the same name = stop, never guess.
    param($Hits, [Parameter(Mandatory)] [string] $Name)
    $h = @($Hits | Where-Object { $_ })
    if ($h.Count -gt 1) { throw "$($h.Count) objects are called '$Name'. Remove the extra one first." }
    return $h | Select-Object -First 1
}
function Get-OneByName {
    param([Parameter(Mandatory)] [string] $Path, [Parameter(Mandatory)] [string] $Name)
    $full = Get-LabName $Name
    return Select-One -Name $full -Hits (Get-GraphAll -Path "v1.0/$Path`?`$filter=$([uri]::EscapeDataString("displayName eq '$full'"))")
}
function Get-CaseByName {
    # The eDiscovery list isn't documented to filter by name, so filter here.
    $full = Get-LabName $script:CaseName
    return Select-One -Name $full -Hits (Get-GraphAll -Path 'v1.0/security/cases/ediscoveryCases' | Where-Object { $_.displayName -eq $full })
}
function Get-CaPolicy {
    $full = Get-LabName $script:CaName
    return Select-One -Name $full -Hits (Get-GraphAll -Path 'v1.0/identity/conditionalAccess/policies' | Where-Object { $_.displayName -eq $full })
}

function Get-Upn { param([Parameter(Mandatory)] $Leaver) return "$($Leaver.Alias)@$($cfg.UpnSuffix)" }
function Get-UserByUpn {
    param([Parameter(Mandatory)] [string] $Upn)
    return Get-GraphAll -Path "v1.0/users?`$filter=$([uri]::EscapeDataString("userPrincipalName eq '$Upn'"))&`$select=id,userPrincipalName,displayName,assignedLicenses" | Select-Object -First 1
}
function Get-OneDriveUrl {
    param([Parameter(Mandatory)] $Leaver)
    return "https://$($cfg.SharePointName)-my.sharepoint.com/personal/$((Get-Upn $Leaver) -replace '[@.]', '_')"
}

function Get-FeedRows {
    # HR's roster, minus anyone whose InHrFeed is off.
    $skip = @($cfg.Leavers | Where-Object { -not $_.InHrFeed } | ForEach-Object { Get-Upn $_ })
    return @(Import-Csv -Path $script:Roster | Where-Object { $skip -notcontains $_.UserPrincipalName })
}

function Test-HrRows {
    # The limits on Microsoft's page: ISO dates, last day within -6 months / +1 year, 500 rows. Returns the problems found.
    param($Rows)
    $rows = @($Rows)
    if ($rows.Count -gt 500) { "$($rows.Count) rows: send 500 at most per file" }
    $style = [Globalization.DateTimeStyles]::RoundtripKind; $inv = [Globalization.CultureInfo]::InvariantCulture
    foreach ($r in $rows) {
        if ($r.UserPrincipalName -notmatch '^[^@\s,"]+@[^@\s,"]+$') { "not a sign-in name: '$($r.UserPrincipalName)'" }
        $a = [DateTimeOffset]::MinValue; $b = [DateTimeOffset]::MinValue
        if ($r.ResignationDate -notmatch '^\d{4}-\d\d-\d\dT' -or -not [DateTimeOffset]::TryParse($r.ResignationDate, $inv, $style, [ref] $a)) { "bad ResignationDate for $($r.UserPrincipalName)"; continue }
        if ($r.LastWorkingDate -notmatch '^\d{4}-\d\d-\d\dT' -or -not [DateTimeOffset]::TryParse($r.LastWorkingDate, $inv, $style, [ref] $b)) { "bad LastWorkingDate for $($r.UserPrincipalName)"; continue }
        if ($b -lt $a) { "last day is before the resignation for $($r.UserPrincipalName)" }
        if ($b -lt [DateTimeOffset]::UtcNow.AddMonths(-6) -or $b -gt [DateTimeOffset]::UtcNow.AddYears(1)) { "last day is outside Microsoft's window for $($r.UserPrincipalName)" }
    }
}

function Write-Step { param([int] $N, [string] $Text) Write-Host ("`n# Step {0} · {1}" -f $N, $Text) -ForegroundColor Cyan }
function Write-Portal { param([string] $Text) Write-Host "  PORTAL ONLY: $Text" -ForegroundColor Yellow }

function Get-LabRoleGroup {
    # The portal shows "Insider Risk Management". PowerShell may call the same group InsiderRiskManagement.
    param([Parameter(Mandatory)] [string] $Name)
    $n = $Name -replace '\s', ''
    $g = Select-One -Name $Name -Hits (Get-RoleGroup | Where-Object { ("$($_.Name)" -replace '\s', '') -eq $n -or ("$($_.DisplayName)" -replace '\s', '') -eq $n })
    if (-not $g) { throw "Role group '$Name' was not found." }
    return $g
}
function Test-RoleMember {
    # Purview returns the sign-in name as Alias. The ID and mail fields come back empty (seen live 2026-12-30).
    param([Parameter(Mandatory)] $RoleGroup, [Parameter(Mandatory)] [string] $Upn)
    return [bool] @(Get-RoleGroupMember -Identity $RoleGroup.Name | Where-Object { $_.Alias -eq $Upn }).Count
}
