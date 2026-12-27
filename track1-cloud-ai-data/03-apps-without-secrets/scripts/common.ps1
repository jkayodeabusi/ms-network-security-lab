# T1·03 · shared helpers, dot-sourced by every script in this folder.
# Entra calls go to Microsoft Graph through Invoke-MgGraphRequest. Azure calls go through the Azure CLI.

$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'   # snapshots and outputs (git-ignored)
$script:GraphAppId = '00000003-0000-0000-c000-000000000000'
# Tenants that own Microsoft's own apps. Their service principals are left out of the review.
$script:MicrosoftTenants = 'f8cdef31-a31e-4b4a-93e4-5f571e91255a', '72f988bf-86f1-41af-91ab-2d7cd011db47'
$script:AiAppName = 'AI Mail Assistant (simulated)'
$script:SyncAppName = 'Payroll Sync'
# Permissions that let an app read or change what people write, store or say. A fixed rule, not a config value.
$script:RiskyScope = '^(Mail|MailboxSettings|MailboxFolder|MailboxItem|Files|Sites|Chat|ChannelMessage|Calendars|Contacts|Notes|OnlineMeeting|EWS|IMAP|POP|EAS|full_access|user_impersonation)|ReadWrite|\.All$'

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    # Your real tenant values live in config.local.psd1 (git-ignored, never pushed). Any key in it overrides config.psd1.
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.TenantId -like 'YOUR-*' -or $cfg.SubscriptionId -like 'YOUR-*' -or $cfg.UpnSuffix -like 'YOUR-*') {
        throw 'config: set TenantId, UpnSuffix, OperatorUpn and SubscriptionId in config.local.psd1 (dev tenant and test subscription).'
    }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

function Connect-LabGraph {
    param([Parameter(Mandatory)] $Config, [switch] $ReadOnly)
    # Least privilege: the only scopes this lab asks for.
    $scopes = if ($ReadOnly) {
        @('Policy.Read.All', 'Policy.Read.PermissionGrant', 'Application.Read.All', 'Directory.Read.All', 'User.Read.All')
    } else {
        @('Policy.Read.All',
          'Policy.ReadWrite.Authorization',             # Step 3, user consent setting
          'Policy.ReadWrite.PermissionGrant',           # Step 3, low-impact classification
          'Policy.ReadWrite.ConsentRequest',            # Step 4, admin consent workflow
          'Policy.ReadWrite.ApplicationConfiguration',  # Step 7, no new secrets
          'Policy.ReadWrite.ConditionalAccess',         # Step 8, only used when EnableWorkloadIdCa is on
          'Application.ReadWrite.All',                  # Steps 2, 6, 7
          'AppRoleAssignment.ReadWrite.All',            # Step 2, remove application permissions
          'DelegatedPermissionGrant.ReadWrite.All',     # Step 2, remove user consents
          'User.ReadWrite.All', 'User.RevokeSessions.All', 'Directory.Read.All')
    }
    Connect-MgGraph -TenantId $Config.TenantId -Scopes $scopes -NoWelcome
    # Guard: stop if this session is signed in to the wrong tenant or as the wrong account.
    $ctx = Get-MgContext
    if ($Config.TenantId -match '^[0-9a-fA-F-]{36}$' -and $ctx.TenantId -ne $Config.TenantId) {
        Disconnect-MgGraph | Out-Null; throw 'Signed in to a different tenant from the one in config. Stopped.'
    }
    if ($Config.OperatorUpn -and $ctx.Account -ne $Config.OperatorUpn) {
        Disconnect-MgGraph | Out-Null; throw 'Signed in with a different account from OperatorUpn in config. Stopped.'
    }
}

function Invoke-Graph {
    # One wrapper for every Graph call. Writes go through -WhatIf / ShouldProcess.
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)] [ValidateSet('GET', 'POST', 'PATCH', 'PUT', 'DELETE')] [string] $Method,
        [Parameter(Mandatory)] [string] $Path,          # e.g. 'v1.0/policies/roleManagementPolicies'
        $Body,
        [string] $What = $Path
    )
    $req = @{ Method = $Method; Uri = "https://graph.microsoft.com/$Path"; OutputType = 'PSObject' }
    if ($null -ne $Body) { $req.Body = ($Body | ConvertTo-Json -Depth 20); $req.ContentType = 'application/json' }
    if ($Method -ne 'GET' -and -not $PSCmdlet.ShouldProcess($What, $Method)) { return }
    try { return Invoke-MgGraphRequest @req }
    catch {
        # Keep Graph's own error text (code + message), not just "Bad Request".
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

function Get-UserByUpn {
    param([Parameter(Mandatory)] [string] $Upn)
    try {
        return Invoke-Graph -Method GET -Path ("v1.0/users/{0}?`$select=id,userPrincipalName,onPremisesSyncEnabled" -f [uri]::EscapeDataString($Upn))
    } catch { return $null }
}

function Get-AzJson {
    # Runs a read-only az command and returns objects, or nothing if it isn't there. az writes 'not found' to stderr, and
    # Windows PowerShell 5.1 turns that into a stop, so it's relaxed for this one call.
    $ErrorActionPreference = 'Continue'
    $out = & az @args --output json --only-show-errors 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $out) { return }
    foreach ($item in (($out -join "`n") | ConvertFrom-Json)) { $item }
}

function Get-ByName {
    # One application or service principal by display name. Two with the same name = stop, never guess.
    param([ValidateSet('applications', 'servicePrincipals')] [string] $Type, [Parameter(Mandatory)] [string] $DisplayName)
    $f = [uri]::EscapeDataString("displayName eq '$($DisplayName -replace "'", "''")'")
    $hits = @(Get-GraphAll -Path "v1.0/$Type`?`$filter=$f")
    if ($hits.Count -gt 1) { throw "$($hits.Count) $Type are called '$DisplayName'. Use the one you mean by app ID." }
    return $hits | Select-Object -First 1
}

function Get-UserConsentPolicies {
    # Every policy that decides what ordinary users may consent to for themselves.
    param([Parameter(Mandatory)] $AuthorizationPolicy)
    return @($AuthorizationPolicy.defaultUserRolePermissions.permissionGrantPoliciesAssigned | Where-Object { $_ -like 'ManagePermissionGrantsForSelf.*' })
}

function Save-Snapshot {
    # Saves the original setting ONCE. A second run must not overwrite the original with the lab's own value.
    param([Parameter(Mandatory)] [string] $Name, [Parameter(Mandatory)] $Value)
    $file = Join-Path $script:StateDir "$Name-before.json"
    if (-not (Test-Path $file)) { ConvertTo-Json -InputObject $Value -Depth 20 | Set-Content -Path $file -Encoding UTF8 -WhatIf:$false }
}

function Write-Step { param([int] $N, [string] $Text) Write-Host ("`n# Step {0} · {1}" -f $N, $Text) -ForegroundColor Cyan }
function Write-Portal { param([string] $Text) Write-Host "  PORTAL ONLY: $Text" -ForegroundColor Yellow }
