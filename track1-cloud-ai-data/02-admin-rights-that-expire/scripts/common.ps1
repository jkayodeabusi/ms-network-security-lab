# T1·02 · shared helpers, dot-sourced by deploy.ps1, verify.ps1, teardown.ps1 and convert-to-eligible.ps1.
# Entra calls go to Microsoft Graph through Invoke-MgGraphRequest. Azure PIM calls go to Azure Resource Manager through
# 'az rest', because Azure role settings are NOT in Graph (facts.md P8).

$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'   # snapshots and outputs (git-ignored)
$script:ArmApi   = '2020-10-01'                        # Microsoft.Authorization PIM API version used in the docs

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    # Your real tenant values live in config.local.psd1 (git-ignored, never pushed). Any key in it overrides config.psd1.
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.OperatorUpn -and ($cfg.BreakGlassUpns -contains $cfg.OperatorUpn)) {
        throw 'config: OperatorUpn (the account you run the lab with) must not be a break-glass account.'
    }
    if (-not $cfg.BreakGlassUpns -or $cfg.BreakGlassUpns.Count -lt 1) {
        throw 'config: BreakGlassUpns is empty (set it in config.local.psd1). Add your EXISTING emergency-access accounts before running anything.'
    }
    if ($cfg.TenantId -like 'YOUR-*' -or $cfg.SubscriptionId -like 'YOUR-*') {
        throw 'config.psd1: set TenantId, UpnSuffix and SubscriptionId to your dev tenant and test subscription.'
    }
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
    # Least privilege: the only scopes this lab asks for.
    $scopes = if ($ReadOnly) {
        @('RoleManagement.Read.Directory', 'RoleManagementPolicy.Read.Directory', 'AdministrativeUnit.Read.All',
          'Policy.Read.All', 'Organization.Read.All', 'User.Read.All', 'Group.Read.All', 'UserAuthenticationMethod.Read.All')
    } else {
        @('RoleManagement.ReadWrite.Directory',          # role assignments, AU-scoped roles
          'RoleManagementPolicy.ReadWrite.Directory',    # PIM role settings (Step 2)
          'RoleEligibilitySchedule.ReadWrite.Directory', # eligible assignments (Steps 2, 10)
          'RoleAssignmentSchedule.ReadWrite.Directory',  # remove active assignments (Step 10)
          'AdministrativeUnit.ReadWrite.All',            # Step 5
          'Policy.ReadWrite.ConditionalAccess', 'Policy.Read.All', 'Organization.Read.All', 'Application.Read.All',   # CA + auth contexts
          'User.ReadWrite.All', 'Group.Read.All', 'UserAuthenticationMethod.Read.All')
    }
    $scopes = @($scopes) + @($ExtraScopes)   # e.g. teardown adds Group.ReadWrite.All to delete the lab group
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

function Invoke-Arm {
    # Azure Resource Manager through 'az rest' (uses your 'az login' session). Body goes via a temp file, so JSON
    # quoting survives Windows PowerShell 5.1.
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)] [ValidateSet('GET', 'PATCH', 'PUT', 'DELETE')] [string] $Method,
        [Parameter(Mandatory)] [string] $Path,          # starts with /subscriptions/...
        $Body,
        [string] $What = $Path
    )
    $sep = if ($Path -like '*`?*') { '&' } else { '?' }
    $url = "https://management.azure.com$Path${sep}api-version=$script:ArmApi"
    $argList = @('rest', '--method', $Method.ToLower(), '--url', $url, '--only-show-errors', '--output', 'json')
    if ($Method -ne 'GET' -and -not $PSCmdlet.ShouldProcess($What, $Method)) { return }
    $tmp = $null
    if ($null -ne $Body) {
        # Housekeeping file, so it ignores -WhatIf (we only get here once the change itself is approved).
        $tmp = New-TemporaryFile -WhatIf:$false
        $Body | ConvertTo-Json -Depth 20 | Set-Content -Path $tmp -Encoding UTF8 -WhatIf:$false
        $argList += @('--body', "@$($tmp.FullName)", '--headers', 'Content-Type=application/json')
    }
    try {
        $out = & az @argList
        if ($LASTEXITCODE -ne 0) { throw "az rest $Method $Path failed (exit $LASTEXITCODE)." }
        if ($out) { return ($out -join "`n") | ConvertFrom-Json }
    } finally { if ($tmp) { Remove-Item $tmp -ErrorAction SilentlyContinue -WhatIf:$false } }
}

function Invoke-AzList {
    # Runs an 'az ... list' and returns the items one by one. Filtering happens here in PowerShell, not in --query:
    # on Windows az runs through cmd.exe, which mangles JMESPath parentheses such as length(@) or starts_with(...).
    $out = & az @args --output json --only-show-errors
    if ($LASTEXITCODE -ne 0 -or -not $out) { return }
    foreach ($item in (($out -join "`n") | ConvertFrom-Json)) { $item }
}

function Get-UserByUpn {
    param([Parameter(Mandatory)] [string] $Upn)
    try {
        return Invoke-Graph -Method GET -Path ("v1.0/users/{0}?`$select=id,userPrincipalName,onPremisesSyncEnabled" -f [uri]::EscapeDataString($Upn))
    } catch { return $null }
}

function Get-GroupByName {
    param([Parameter(Mandatory)] [string] $DisplayName)
    $f = [uri]::EscapeDataString("displayName eq '$DisplayName'")
    return @((Invoke-Graph -Method GET -Path "v1.0/groups?`$filter=$f&`$select=id,displayName").value) | Select-Object -First 1
}

function Get-ActiveRoleAssignments {
    # Active (standing or activated) Entra role assignments for one role, tenant scope.
    param([Parameter(Mandatory)] [string] $RoleId, [string] $PrincipalId)
    $f = "roleDefinitionId eq '$RoleId'"
    if ($PrincipalId) { $f += " and principalId eq '$PrincipalId'" }
    return @((Invoke-Graph -Method GET -Path ("v1.0/roleManagement/directory/roleAssignments?`$filter={0}" -f [uri]::EscapeDataString($f))).value)
}

function Get-EligibleRoleSchedules {
    param([Parameter(Mandatory)] [string] $RoleId, [string] $PrincipalId)
    $f = "roleDefinitionId eq '$RoleId'"
    if ($PrincipalId) { $f += " and principalId eq '$PrincipalId'" }
    return @((Invoke-Graph -Method GET -Path ("v1.0/roleManagement/directory/roleEligibilitySchedules?`$filter={0}" -f [uri]::EscapeDataString($f))).value)
}

function Get-EntraRolePolicy {
    # The PIM settings ("role management policy") behind one Entra role. Documented lookup (facts.md L2).
    param([Parameter(Mandatory)] [string] $RoleId)
    $f = "scopeId eq '/' and scopeType eq 'DirectoryRole' and roleDefinitionId eq '$RoleId'"
    $a = @((Invoke-Graph -Method GET -Path ("v1.0/policies/roleManagementPolicyAssignments?`$filter={0}" -f [uri]::EscapeDataString($f))).value) |
        Select-Object -First 1
    if (-not $a) { throw "No PIM policy assignment found for role $RoleId." }
    return Invoke-Graph -Method GET -Path "v1.0/policies/roleManagementPolicies/$($a.policyId)?`$expand=rules"
}

function New-RuleTarget {
    param([ValidateSet('EndUser', 'Admin')] [string] $Caller, [ValidateSet('Assignment', 'Eligibility')] [string] $Level)
    return @{ '@odata.type' = 'microsoft.graph.unifiedRoleManagementPolicyRuleTarget'; caller = $Caller
              operations = @('All'); level = $Level; inheritableSettings = @(); enforcedSettings = @() }
}

function Get-AzureRolePolicy {
    # The PIM settings behind one Azure role at one scope. List assignments, filter client-side (facts.md L3).
    param([Parameter(Mandatory)] [string] $Scope, [Parameter(Mandatory)] [string] $RoleGuid)
    $list = Invoke-Arm -Method GET -Path "$Scope/providers/Microsoft.Authorization/roleManagementPolicyAssignments"
    $a = @($list.value) | Where-Object { $_.properties.roleDefinitionId -like "*/roleDefinitions/$RoleGuid" } | Select-Object -First 1
    if (-not $a) { throw "No PIM policy assignment for Azure role $RoleGuid at $Scope." }
    $policyName = ($a.properties.policyId -split '/')[-1]
    return Invoke-Arm -Method GET -Path "$Scope/providers/Microsoft.Authorization/roleManagementPolicies/$policyName"
}

function Get-CaPolicyByName {
    param([Parameter(Mandatory)] [string] $DisplayName)
    return @((Invoke-Graph -Method GET -Path 'v1.0/identity/conditionalAccess/policies').value) |
        Where-Object { $_.displayName -eq $DisplayName } | Select-Object -First 1
}

function Set-CaPolicy {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [hashtable] $Policy)
    $existing = Get-CaPolicyByName -DisplayName $Policy.displayName
    if ($existing) {
        Invoke-Graph -Method PATCH -Path "v1.0/identity/conditionalAccess/policies/$($existing.id)" -Body $Policy `
            -What "CA policy '$($Policy.displayName)' (update, state=$($Policy.state))" | Out-Null
    } else {
        Invoke-Graph -Method POST -Path 'v1.0/identity/conditionalAccess/policies' -Body $Policy `
            -What "CA policy '$($Policy.displayName)' (create, state=$($Policy.state))" | Out-Null
    }
}

function Set-AuthContext {
    # Authentication contexts c1..c25. Documented create is beta (facts.md L4). Create only if missing.
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [string] $Id, [Parameter(Mandatory)] [string] $DisplayName, [string] $Description)
    $all = @((Invoke-Graph -Method GET -Path 'beta/identity/conditionalAccess/authenticationContextClassReferences').value)
    if ($all | Where-Object { $_.id -eq $Id }) {
        $used = $all | Where-Object { $_.id -eq $Id }
        if ($used.displayName -ne $DisplayName) {
            Write-Warning "Authentication context $Id already exists as '$($used.displayName)'. Change the id in config.psd1 if it belongs to something else."
        }
        return
    }
    Invoke-Graph -Method POST -Path 'beta/identity/conditionalAccess/authenticationContextClassReferences' `
        -What "authentication context $Id" -Body @{ id = $Id; displayName = $DisplayName; description = $Description; isAvailable = $true } | Out-Null
}

function Get-BreakGlassIds {
    param([Parameter(Mandatory)] $Config)
    $ids = @()
    foreach ($bg in $Config.BreakGlassUpns) {
        $u = Get-UserByUpn -Upn $bg
        if (-not $u) { throw "Break-glass account '$bg' not found. Create it yourself first (guide Step 1)." }
        $ids += $u.id
    }
    return , $ids
}

function Get-TestUser {
    param([Parameter(Mandatory)] $Config, [Parameter(Mandatory)] [string] $Kind)
    return @($Config.TestUsers | Where-Object { $_.Kind -eq $Kind } | ForEach-Object { "$($_.Alias)@$($Config.UpnSuffix)" })
}

function Write-Step { param([int] $N, [string] $Text) Write-Host ("`n# Step {0} · {1}" -f $N, $Text) -ForegroundColor Cyan }
function Write-Portal { param([string] $Text) Write-Host "  PORTAL ONLY: $Text" -ForegroundColor Yellow }
