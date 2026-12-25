# T1·04 · shared helpers, dot-sourced by every script in this folder.
# Entra calls go to Microsoft Graph through Invoke-MgGraphRequest. Azure calls go through the Azure CLI.

$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'   # run-time outputs (git-ignored)
$script:GraphAppId = '00000003-0000-0000-c000-000000000000'
$script:OldAppName    = 'Loan intake agent (old app)'
$script:BlueprintName = 'Loan agents blueprint'
$script:AgentName     = 'Loan intake agent'
$script:SponsorGroup  = 'Agent sponsors'
$script:LoansGroup    = 'Loan applications'
$script:BoardGroup    = 'Board papers'
$script:CaName        = 'Block agents we have not approved'
# Sites permissions that open every site in the tenant. A fixed rule, not a config value.
$script:BigSiteKeys = 'Sites.Read.All', 'Sites.ReadWrite.All', 'Sites.Manage.All', 'Sites.FullControl.All', 'Files.Read.All', 'Files.ReadWrite.All'

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    # Your real tenant values live in config.local.psd1 (git-ignored, never pushed). Any key in it overrides config.psd1.
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.TenantId -like 'YOUR-*' -or $cfg.SubscriptionId -like 'YOUR-*' -or $cfg.UpnSuffix -like 'YOUR-*' -or $cfg.OperatorUpn -like 'YOUR-*') {
        throw 'config: set TenantId, UpnSuffix, OperatorUpn and SubscriptionId in config.local.psd1 (dev tenant and test subscription).'
    }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

function Connect-LabGraph {
    param([Parameter(Mandatory)] $Config, [switch] $ReadOnly)
    # Least privilege: the only scopes this lab asks for.
    $scopes = if ($ReadOnly) {
        @('Application.Read.All', 'AgentIdentityBlueprint.Read.All', 'AgentIdentity.Read.All', 'Directory.Read.All', 'Policy.Read.All')
    } else {
        @('AgentIdentityBlueprint.Create', 'AgentIdentityBlueprint.AddRemoveCreds.All', 'AgentIdentityBlueprint.DeleteRestore.All',
          'AgentIdentityBlueprintPrincipal.Create', 'AgentIdentityBlueprintPrincipal.DeleteRestore.All',
          'AgentIdentity.Create.All', 'AgentIdentity.EnableDisable.All', 'AgentIdentity.DeleteRestore.All',
          'AgentIdentity.ReadWrite.All',             # Step 3, change a sponsor
          'Application.ReadWrite.All',               # the old app
          'DelegatedPermissionGrant.ReadWrite.All',  # Step 5, Sites.Selected for the agent's own account
          'AppRoleAssignment.ReadWrite.All',         # Step 6, take the big key from the old app; verify -TryBigKey
          'Sites.FullControl.All',                   # Step 5, open one site to the agent; sample files
          'User.ReadWrite.All',                      # test users, and the agent's own account
          'Group.ReadWrite.All', 'Directory.Read.All',
          'Policy.Read.All', 'Policy.ReadWrite.ConditionalAccess')   # Step 8, only used when EnableAgentCa is on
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

function Get-OneByName {
    # One object by its exact display name. Two with the same name = stop, never guess.
    param([Parameter(Mandatory)] [string] $Path, [Parameter(Mandatory)] [string] $Name)
    $full = "$($cfg.Prefix) $Name"
    $f = [uri]::EscapeDataString("displayName eq '$full'")
    $hits = @(Get-GraphAll -Path "v1.0/$Path`?`$filter=$f")
    if ($hits.Count -gt 1) { throw "$($hits.Count) objects in $Path are called '$full'. Remove the extra one first." }
    return $hits | Select-Object -First 1
}

function Get-Blueprint { return Get-OneByName -Path 'applications' -Name $script:BlueprintName }
function Get-Agent {
    # Listed by type, so a plain app with the same name can never be taken for the agent identity.
    $hits = @(Get-GraphAll -Path 'v1.0/servicePrincipals/microsoft.graph.agentIdentity' | Where-Object { $_.displayName -eq "$($cfg.Prefix) $script:AgentName" })
    if ($hits.Count -gt 1) { throw 'Two agent identities have the lab name. Remove the extra one first.' }
    return $hits | Select-Object -First 1
}

function Get-AgentAccount {
    # The agent's own user account, or nothing. identityParentId says which agent it belongs to.
    $u = Get-UserByUpn -Upn "$($cfg.AgentAccount.Alias)@$($cfg.UpnSuffix)"
    if ($u) { return Invoke-Graph -Method GET -Path "v1.0/users/$($u.id)/microsoft.graph.agentUser?`$select=id,displayName,accountEnabled,identityParentId" }
}
function Get-AgentGrants {
    # What the agent may do while it acts as an account (delegated permissions).
    param([Parameter(Mandatory)] [string] $AgentObjectId)
    return @(Get-GraphAll -Path "v1.0/oauth2PermissionGrants?`$filter=clientId eq '$AgentObjectId'")
}

function Get-LivingSponsors {
    # The people who still work here and answer for this agent. Groups are opened up. $null = Graph refused to say.
    param([Parameter(Mandatory)] [string] $AgentObjectId)
    try { $sponsors = @(Get-GraphAll -Path "v1.0/servicePrincipals/$AgentObjectId/microsoft.graph.agentIdentity/sponsors") }
    catch { if ("$_" -match 'Forbidden|Authorization_RequestDenied|403|not supported') { return $null } else { throw } }
    $people = foreach ($s in $sponsors) {
        if ($s.'@odata.type' -eq '#microsoft.graph.group') { Get-GroupPeople -GroupId $s.id } else { Get-LivingUser -Id $s.id }
    }
    return , @($people | Where-Object { $_ } | Sort-Object id -Unique)
}
function Get-LivingUser {
    param([Parameter(Mandatory)] [string] $Id)
    try { $u = Invoke-Graph -Method GET -Path "v1.0/users/$Id`?`$select=id,displayName,accountEnabled" }
    catch { if ("$_" -match '404|NotFound|does not exist') { return } else { throw } }
    if ($u.accountEnabled) { return $u }
}
function Get-GroupPeople {
    param([Parameter(Mandatory)] [string] $GroupId)
    return @(Get-GraphAll -Path "v1.0/groups/$GroupId/members?`$select=id,displayName,accountEnabled" | Where-Object { $_.accountEnabled })
}

function Set-LabUser {
    # Creates a test user with a random password that is thrown away. Nobody signs in as them.
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] $User)
    $upn = "$($User.Alias)@$($cfg.UpnSuffix)"
    $u = Get-UserByUpn -Upn $upn
    if (-not $u) {
        $pw = -join ((48..57) + (65..90) + (97..122) + (33, 35, 36, 37, 42) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
        $u = Invoke-Graph -Method POST -Path 'v1.0/users' -What "test user $($User.Alias)" -Body @{
            accountEnabled = $true; displayName = $User.DisplayName; mailNickname = $User.Alias; userPrincipalName = $upn
            usageLocation = $cfg.UsageLocation; passwordProfile = @{ forceChangePasswordNextSignIn = $true; password = $pw } }
        $pw = $null
    }
    return $u
}

function Invoke-WithRetry {
    # A new Entra object takes a moment to spread, so the next call can say NotFound. Anything else stops at once.
    param([Parameter(Mandatory)] [scriptblock] $Do, [int] $Tries = 8, [int] $Seconds = 15)
    for ($i = 1; ; $i++) {
        try { return & $Do }
        catch {
            if ($i -ge $Tries -or "$_" -notmatch 'not found|NotFound|does not exist|PrincipalDoesNotExist|404') { throw }
            Write-Host "  Entra hasn't caught up yet. Retry $i in $Seconds s..."; Start-Sleep -Seconds $Seconds
        }
    }
}

function Invoke-LabBicep {
    param([Parameter(Mandatory)] [string] $File, [Parameter(Mandatory)] [hashtable] $Values)
    $p = @{}; foreach ($k in $Values.Keys) { $p[$k] = @{ value = $Values[$k] } }
    $paramsFile = Join-Path $script:StateDir "$File.parameters.json"
    @{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = $p } |
        ConvertTo-Json -Depth 10 | Set-Content -Path $paramsFile -Encoding UTF8 -WhatIf:$false
    for ($try = 1; $try -le 4; $try++) {
        $out = az deployment group create --resource-group $cfg.ResourceGroup --name "t104-$File" `
            --template-file (Join-Path $script:LabRoot "bicep/$File.bicep") --parameters "@$paramsFile" --query 'properties.outputs' --output json --only-show-errors
        if ($LASTEXITCODE -eq 0) { if ($out) { return ($out -join "`n") | ConvertFrom-Json }; return }
        if ($try -lt 4) { Write-Warning "Attempt $try failed. NotFound = Entra replication. Retrying in 30 s..."; Start-Sleep -Seconds 30 }
    }
    throw "Bicep deployment of $File failed. See the az output above."
}

function Get-LabSiteId {
    # The SharePoint site behind a Microsoft 365 group. A new group's site can take a few minutes to appear.
    param([Parameter(Mandatory)] [string] $GroupName)
    $g = Get-OneByName -Path 'groups' -Name $GroupName
    if (-not $g) { return }
    return (Invoke-WithRetry -Tries 20 -Do { Invoke-Graph -Method GET -Path "v1.0/groups/$($g.id)/sites/root?`$select=id" }).id
}

function Invoke-AgentRun {
    # Runs the simulated agent once in a container, prints its log, deletes the container. Returns the RESULT line.
    param([Parameter(Mandatory)] [ValidateSet('Old', 'New')] [string] $Which)
    if ($Which -eq 'Old') { $client = (Get-OneByName -Path 'applications' -Name $script:OldAppName).appId; $agent = ''; $account = '' }
    else { $client = (Get-Blueprint).appId; $agent = "$((Get-Agent).id)"; $account = "$((Get-AgentAccount).id)" }   # an agent's object ID is also its client ID
    if (-not $client -or ($Which -eq 'New' -and (-not $agent -or -not $account))) { throw "The $Which agent isn't in the tenant." }
    $name = "ci-t104-$($Which.ToLower())-r$(Get-Date -Format 'HHmmss')"
    $null = Invoke-LabBicep -File 'run-agent' -Values @{ name = $name; mode = $(if ($Which -eq 'Old') { 'old' } else { 'agent' }); clientId = $client; agentId = $agent; accountId = $account
        loanSiteId = (Get-LabSiteId $script:LoansGroup); boardSiteId = (Get-LabSiteId $script:BoardGroup) }
    for ($i = 0; $i -lt 30; $i++) {
        $state = az container show --resource-group $cfg.ResourceGroup --name $name --query 'containers[0].instanceView.currentState.state' --output tsv --only-show-errors
        if ($state -eq 'Terminated') { break }
        Start-Sleep -Seconds 10
    }
    $log = @(az container logs --resource-group $cfg.ResourceGroup --name $name --only-show-errors | Where-Object { $_ })
    az container delete --resource-group $cfg.ResourceGroup --name $name --yes --only-show-errors | Out-Null
    $log | ForEach-Object { Write-Host "  $_" }
    $log | Set-Content -Path (Join-Path $script:StateDir "run-$($Which.ToLower()).txt") -Encoding UTF8
    return "$(@($log | Where-Object { $_ -like 'RESULT: *' })[-1])" -replace '^RESULT: ', ''
}

function Write-Step { param([int] $N, [string] $Text) Write-Host ("`n# Step {0} · {1}" -f $N, $Text) -ForegroundColor Cyan }
function Write-Portal { param([string] $Text) Write-Host "  PORTAL ONLY: $Text" -ForegroundColor Yellow }
