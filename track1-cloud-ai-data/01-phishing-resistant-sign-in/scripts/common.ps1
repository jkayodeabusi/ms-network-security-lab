# T1·01 · shared helpers, dot-sourced by deploy.ps1, verify.ps1 and teardown.ps1.
# Everything talks to Microsoft Graph through Invoke-MgGraphRequest, so each call on screen is the plain REST
# method, path and JSON body. The only module needed is Microsoft.Graph.Authentication.

$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'   # snapshots and outputs (git-ignored)

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    # Your real tenant values live in config.local.psd1 (git-ignored, never pushed). Any key in it overrides config.psd1.
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.OperatorUpn -and ($cfg.BreakGlassUpns -contains $cfg.OperatorUpn)) {
        throw 'config: OperatorUpn (the account you run the lab with) must not be a break-glass account.'
    }
    if (-not $cfg.BreakGlassUpns -or $cfg.BreakGlassUpns.Count -lt 1) {
        throw 'config: BreakGlassUpns is empty (set it in config.local.psd1). Add at least one EXISTING emergency-access account before running anything.'
    }
    if ($cfg.TenantId -like 'YOUR-*') { throw 'config.psd1: set TenantId and UpnSuffix to your dev tenant.' }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

function Assert-TenantPlans {
    # Stop early, with a plain message, if the tenant lacks a licence the lab needs.
    # Service plan names: AAD_PREMIUM = Entra ID P1, AAD_PREMIUM_P2 = Entra ID P2, INTUNE_A = Intune.
    param([Parameter(Mandatory)] [hashtable] $Plans)   # plan name -> why the lab needs it
    $skus = @((Invoke-Graph -Method GET -Path 'v1.0/subscribedSkus').value) | Where-Object { $_.capabilityStatus -in 'Enabled', 'Warning' }
    $have = @($skus | ForEach-Object { $_.servicePlans } | Where-Object { $_.provisioningStatus -ne 'Disabled' } | ForEach-Object { $_.servicePlanName })
    $missing = @($Plans.Keys | Where-Object { $_ -notin $have })
    if ($missing) {
        $lines = ($missing | ForEach-Object { "  - $_ ($($Plans[$_]))" }) -join "`n"
        throw "This tenant is missing licences the lab needs:`n$lines`nOffice 365 E5 does NOT include these. Add a Microsoft 365 E5 or Entra ID P2 + Intune trial (README, COST / LICENCE), assign it to your admin and test users, then run again."
    }
}

function Connect-LabGraph {
    param([Parameter(Mandatory)] $Config, [switch] $ReadOnly, [string[]] $ExtraScopes = @())
    # Least privilege: these are the only scopes the lab asks for.
    $scopes = if ($ReadOnly) {
        @('Policy.Read.All', 'Organization.Read.All', 'Group.Read.All', 'User.Read.All', 'DeviceManagementConfiguration.Read.All',
          'UserAuthenticationMethod.Read')
    } else {
        @('Policy.ReadWrite.ConditionalAccess', 'Policy.Read.All', 'Organization.Read.All', 'Application.Read.All',   # CA (F12)
          'Policy.ReadWrite.AuthenticationMethod',                                         # methods (F18)
          'User.ReadWrite.All', 'Group.Read.All', 'UserAuthenticationMethod.ReadWrite.All', # users, TAP
          'DeviceManagementConfiguration.ReadWrite.All')                                   # Intune (F21)
    }
    $scopes = @($scopes) + @($ExtraScopes)   # e.g. teardown adds Group.ReadWrite.All to delete the Bicep-made groups
    Connect-MgGraph -TenantId $Config.TenantId -Scopes $scopes -NoWelcome
    # Guard: stop if this session is signed in to the wrong tenant or as the wrong account.
    $ctx = Get-MgContext
    if ($Config.TenantId -match '^[0-9a-fA-F-]{36}$' -and $ctx.TenantId -ne $Config.TenantId) {
        Disconnect-MgGraph | Out-Null; throw "Signed in to tenant $($ctx.TenantId), not the lab tenant in config. Stopped."
    }
    if ($Config.OperatorUpn -and $ctx.Account -ne $Config.OperatorUpn) {
        Disconnect-MgGraph | Out-Null; throw "Signed in as $($ctx.Account), not OperatorUpn from config. Stopped."
    }
}

function Invoke-Graph {
    # One wrapper for every call: method, path, optional body. Writes go through -WhatIf / ShouldProcess.
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)] [ValidateSet('GET', 'POST', 'PATCH', 'DELETE')] [string] $Method,
        [Parameter(Mandatory)] [string] $Path,          # e.g. 'v1.0/identity/conditionalAccess/policies'
        $Body,
        [string] $What = $Path
    )
    $uri = "https://graph.microsoft.com/$Path"
    $req = @{ Method = $Method; Uri = $uri; OutputType = 'PSObject' }
    if ($null -ne $Body) {
        $req.Body = ($Body | ConvertTo-Json -Depth 20)
        $req.ContentType = 'application/json'
    }
    if ($Method -ne 'GET' -and -not $PSCmdlet.ShouldProcess($What, $Method)) { return }
    try { return Invoke-MgGraphRequest @req }
    catch {
        # Keep Graph's own error text (code + message), not just "Bad Request".
        $detail = if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $_.ErrorDetails.Message } else { $_.Exception.Message }
        throw "$Method $Path failed: $detail"
    }
}

function Get-GroupByName {
    param([Parameter(Mandatory)] [string] $DisplayName)
    $f = [uri]::EscapeDataString("displayName eq '$DisplayName'")
    $r = Invoke-Graph -Method GET -Path "v1.0/groups?`$filter=$f&`$select=id,displayName"
    return @($r.value) | Select-Object -First 1
}

function Get-UserByUpn {
    param([Parameter(Mandatory)] [string] $Upn)
    try { return Invoke-Graph -Method GET -Path "v1.0/users/$([uri]::EscapeDataString($Upn))?`$select=id,userPrincipalName" }
    catch { return $null }
}

function Get-CaPolicyByName {
    param([Parameter(Mandatory)] [string] $DisplayName, [string] $Api = 'v1.0')
    $all = Invoke-Graph -Method GET -Path "$Api/identity/conditionalAccess/policies"
    return @($all.value) | Where-Object { $_.displayName -eq $DisplayName } | Select-Object -First 1
}

function Get-NamedLocationByName {
    param([Parameter(Mandatory)] [string] $DisplayName)
    $all = Invoke-Graph -Method GET -Path 'v1.0/identity/conditionalAccess/namedLocations'
    return @($all.value) | Where-Object { $_.displayName -eq $DisplayName } | Select-Object -First 1
}

function Set-CaPolicy {
    # Create or update one CA policy by display name (idempotent).
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [hashtable] $Policy, [string] $Api = 'v1.0')
    $existing = Get-CaPolicyByName -DisplayName $Policy.displayName -Api $Api
    if ($existing) {
        Invoke-Graph -Method PATCH -Path "$Api/identity/conditionalAccess/policies/$($existing.id)" -Body $Policy `
            -What "CA policy '$($Policy.displayName)' (update, state=$($Policy.state))" | Out-Null
    } else {
        Invoke-Graph -Method POST -Path "$Api/identity/conditionalAccess/policies" -Body $Policy `
            -What "CA policy '$($Policy.displayName)' (create, state=$($Policy.state))" | Out-Null
    }
}

function Get-MethodConfig {
    # Find a method configuration by its @odata.type, so we never guess ids like 'Sms' vs 'sms' (facts F15).
    param([Parameter(Mandatory)] [string] $ODataType)
    $policy = Invoke-Graph -Method GET -Path 'v1.0/policies/authenticationMethodsPolicy'
    return @($policy.authenticationMethodConfigurations) | Where-Object { $_.'@odata.type' -eq $ODataType } |
        Select-Object -First 1
}

function Add-GroupTarget {
    # Merge a group into an existing includeTargets / excludeTargets list without dropping what is already there.
    param($Existing, [Parameter(Mandatory)] [string] $GroupId, [switch] $Include)
    $list = @()
    foreach ($t in @($Existing)) {
        if ($null -eq $t) { continue }
        $item = @{ targetType = $t.targetType; id = $t.id }
        if ($Include -and $null -ne $t.isRegistrationRequired) { $item.isRegistrationRequired = $t.isRegistrationRequired }
        $list += $item
    }
    if (-not ($list | Where-Object { $_.id -eq $GroupId })) {
        $new = @{ targetType = 'group'; id = $GroupId }
        if ($Include) { $new.isRegistrationRequired = $false }
        $list += $new
    }
    return , $list
}

function Write-Step { param([int] $N, [string] $Text) Write-Host ("`n# Step {0} · {1}" -f $N, $Text) -ForegroundColor Cyan }
