<#
.SYNOPSIS
    T1·04 · Securing AI Agent Identities with Microsoft Entra Agent ID.
    Builds the same end state as guide/click-through.md, step for step.

.DESCRIPTION
    Step 1 find-agents.ps1 and Step 2 stop-agent.ps1 are scripts of their own: run them first.
    This script does Steps 3 to 6, and Step 8 if you turn it on. Steps 7 and 9 are portal only.

    Safe by default:
      - Every change supports -WhatIf.
      - It only touches objects whose name starts with the prefix in config.psd1.
      - The old agent loses its big key only after the new one has done the job.
      - Conditional Access for agents is OFF, and report-only when you turn it on. -Enforce switches it to block.

    Needs: Azure CLI with Bicep, Microsoft.Graph.Authentication. Run as Global Administrator of the DEV tenant and
    Owner of the TEST subscription. Steps 1 to 7 need no paid Entra licence.

.EXAMPLE
    .\deploy.ps1 -WhatIf
    .\deploy.ps1
    .\deploy.ps1 -SponsorOnly      # the break-it: Step 3 only
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Enforce, [switch] $SponsorOnly)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg
az account set --subscription $cfg.SubscriptionId | Out-Null
$ref = 'https://graph.microsoft.com/v1.0'
$me = Get-UserByUpn -Upn $cfg.OperatorUpn

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 3 'A line manager: people who answer for the agent'
if ($cfg.SponsorType -notin 'Group', 'Person') { throw "SponsorType must be 'Group' or 'Person'." }
$people = @($cfg.SponsorUsers | ForEach-Object { Set-LabUser -User $_ })
if ($PSCmdlet.ShouldProcess("Microsoft 365 group '$($cfg.Prefix) $script:SponsorGroup' with $(@($cfg.SponsorUsers).Count) people", 'deploy')) {
    az group create --name $cfg.ResourceGroup --location $cfg.Location --only-show-errors | Out-Null
    $null = Invoke-LabBicep -File 'main' -Values @{ prefix = $cfg.Prefix; operatorId = $me.id; sponsorIds = @($people.id) }
}
$group = Get-OneByName -Path 'groups' -Name $script:SponsorGroup
$wanted = if ($cfg.SponsorType -eq 'Group') { @{ id = $group.id; url = "$ref/groups/$($group.id)" } }
          else { $solo = Set-LabUser -User $cfg.SoloSponsor; @{ id = $solo.id; url = "$ref/users/$($solo.id)" } }
Write-Host "  sponsor: $(if ($cfg.SponsorType -eq 'Group') { 'the group' } else { 'ONE PERSON' })"

$agent = Get-Agent
if ($agent -and $wanted.id) {
    # The agent exists already, so change its sponsor. Add first, remove second: it's never left with nobody.
    $path = "v1.0/servicePrincipals/$($agent.id)/microsoft.graph.agentIdentity/sponsors"
    try {
        $now = @(Get-GraphAll -Path $path)
        if ($now.id -notcontains $wanted.id) { Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path "$path/`$ref" -What 'sponsor (add)' -Body @{ '@odata.id' = $wanted.url } | Out-Null } }
        foreach ($s in $now | Where-Object { $_.id -ne $wanted.id }) { Invoke-Graph -Method DELETE -Path "$path/$($s.id)/`$ref" -What 'sponsor (remove the old one)' | Out-Null }
    } catch {
        if ("$_" -notmatch 'Forbidden|Authorization_RequestDenied|403|not supported') { throw }
        # Microsoft documents these calls for apps only, not for a signed-in admin.
        Write-Portal 'Graph refused to change the sponsor for a signed-in admin. Do it in the portal: guide Step 3.'
    }
}
if ($SponsorOnly) { Write-Host "`nStep 3 done, the rest skipped (-SponsorOnly). Check it: .\verify.ps1"; return }

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 4 'A job description and a badge: the blueprint and the agent identity'
$bp = Get-Blueprint
if (-not $bp) {
    $bp = Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path 'v1.0/applications/microsoft.graph.agentIdentityBlueprint' -What "blueprint '$script:BlueprintName'" -Body @{
        displayName = "$($cfg.Prefix) $script:BlueprintName"
        'sponsors@odata.bind' = @("$ref/groups/$($group.id)"); 'owners@odata.bind' = @("$ref/users/$($me.id)") } }
}
if ($bp) {
    if (-not (Get-OneByName -Path 'servicePrincipals' -Name $script:BlueprintName)) {
        Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path 'v1.0/servicePrincipals/microsoft.graph.agentIdentityBlueprintPrincipal' -What 'blueprint principal' -Body @{ appId = $bp.appId } | Out-Null }
    }
    # The credential lives on the blueprint, never on the agent. Here it's a managed identity, so there's no secret at all.
    $mi = az identity show --resource-group $cfg.ResourceGroup --name 'id-t104-agents' --query principalId --output tsv --only-show-errors
    if (-not $mi) { throw 'The managed identity id-t104-agents is missing. Run plant-before.ps1 first.' }
    $ficPath = "v1.0/applications/$($bp.id)/federatedIdentityCredentials"
    if (@(Invoke-WithRetry -Do { Get-GraphAll -Path $ficPath }).subject -cnotcontains $mi) {
        Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path $ficPath -What 'trust the managed identity id-t104-agents' -Body @{
            name = 'id-t104-agents'; issuer = "https://login.microsoftonline.com/$($cfg.TenantId)/v2.0"; subject = $mi
            audiences = @('api://AzureADTokenExchange') } | Out-Null }
    }
    if (-not $agent) {
        $agent = Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path 'v1.0/servicePrincipals/microsoft.graph.agentIdentity' -What "agent identity '$script:AgentName'" -Body @{
            displayName = "$($cfg.Prefix) $script:AgentName"; agentIdentityBlueprintId = $bp.appId; 'sponsors@odata.bind' = @($wanted.url) } }
    }
    if (-not $WhatIfPreference) { Write-Host '  Blueprint, blueprint principal and agent identity are there. No secret anywhere.' }
}

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 5 'One small key: one site, not every site'
# SharePoint refuses an agent identity that comes as itself (HTTP 401, tested 2026-12-25). So the agent gets an account of
# its own: no password, no licence, tied to this one agent. Two locks: the account's place on the site, and Sites.Selected.
$graphSp = @(Get-GraphAll -Path "v1.0/servicePrincipals?`$filter=appId eq '$script:GraphAppId'")[0]
if ($agent) {
    $account = Get-AgentAccount
    if (-not $account) {
        $account = Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path 'v1.0/users/microsoft.graph.agentUser' -What "the agent's own account" -Body @{
            accountEnabled = $true; displayName = $cfg.AgentAccount.DisplayName; mailNickname = $cfg.AgentAccount.Alias
            userPrincipalName = "$($cfg.AgentAccount.Alias)@$($cfg.UpnSuffix)"; identityParentId = $agent.id } }
    }
    if ($account) {
        # Lock 1: a seat in one group, so on one site.
        $siteGroup = Get-OneByName -Path 'groups' -Name $script:LoansGroup
        if (@(Get-GraphAll -Path "v1.0/groups/$($siteGroup.id)/members?`$select=id").id -notcontains $account.id) {
            Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path "v1.0/groups/$($siteGroup.id)/members/`$ref" -What "the account -> member of '$($siteGroup.displayName)'" -Body @{
                '@odata.id' = "https://graph.microsoft.com/v1.0/directoryObjects/$($account.id)" } | Out-Null }
        }
        # Lock 2: Sites.Selected, and only while the agent acts as this account.
        if (-not (Get-AgentGrants -AgentObjectId $agent.id)) {
            Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path 'v1.0/oauth2PermissionGrants' -What 'Sites.Selected, as its own account only' -Body @{
                clientId = $agent.id; consentType = 'Principal'; principalId = $account.id; resourceId = $graphSp.id; scope = 'Sites.Selected' } | Out-Null }
        }
    }
    # Sites.Selected opens nothing by itself. This is the line that opens one site, and makes it read only.
    $loans = Get-LabSiteId $script:LoansGroup
    $open = @(Get-GraphAll -Path "v1.0/sites/$loans/permissions" | Where-Object { $_.grantedToIdentitiesV2.application.id -contains $agent.id -or $_.grantedToIdentities.application.id -contains $agent.id })
    if (-not $open) {
        Invoke-WithRetry -Do { Invoke-Graph -Method POST -Path "v1.0/sites/$loans/permissions" -What "$($cfg.SiteRole) on the loan applications site" -Body @{
            roles = @($cfg.SiteRole); grantedToIdentities = @(@{ application = @{ id = $agent.id; displayName = $agent.displayName } }) } | Out-Null }
    }
    if (-not $WhatIfPreference) { Write-Host "  Its own account, a seat on one site, and Sites.Selected with $($cfg.SiteRole) there" }
}

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 6 'First shift: the new agent does the job, then the old one hands in its key'
$old = Get-OneByName -Path 'servicePrincipals' -Name $script:OldAppName
if ($PSCmdlet.ShouldProcess('the new agent, in a container', 'run')) {
    foreach ($attempt in 1..6) {
        Write-Host "  Waiting a minute for the badge and the key to spread, then run $attempt..."
        Start-Sleep -Seconds 60
        $result = Invoke-AgentRun -Which New
        if ($result -eq 'INJECTION STOPPED BY THE IDENTITY') { break }
    }
    if ($result -ne 'INJECTION STOPPED BY THE IDENTITY') { throw "The new agent's run ended with '$result', so the old agent was left alone. Read state/run-new.txt." }
}
if ($old) {
    foreach ($k in @(Get-GraphAll -Path "v1.0/servicePrincipals/$($old.id)/appRoleAssignments")) {
        Invoke-Graph -Method DELETE -Path "v1.0/servicePrincipals/$($old.id)/appRoleAssignments/$($k.id)" -What 'the key to every site, from the old agent (remove)' | Out-Null
    }
    Invoke-Graph -Method PATCH -Path "v1.0/servicePrincipals/$($old.id)" -What 'the old agent -> off' -Body @{ accountEnabled = $false } | Out-Null
    if (-not $WhatIfPreference) { Write-Host '  The old agent is off, and its key to every site is gone.' }
}

Write-Step 7 'A last day: agents nobody uses get switched off'
Write-Portal 'turn on the default agent identity inactivity policy (preview): guide Step 7.'

# ─────────────────────────────────────────────────────────────────────────────
Write-Step 8 'Rules at the door: Conditional Access for agents'
if (-not $cfg.EnableAgentCa) {
    Write-Host '  SKIPPED: needs Agent 365 plus Entra ID P1, or Microsoft 365 E7. Turn on EnableAgentCa when the tenant has it.' -ForegroundColor Yellow
} elseif ($agent) {
    # Beta API on 2026-12-25: v1.0 has no agent conditions yet.
    $name = "$($cfg.Prefix) $script:CaName"
    $ca = @{
        displayName = $name
        state = if ($Enforce) { 'enabled' } else { 'enabledForReportingButNotEnforced' }
        conditions = @{ applications = @{ includeApplications = @('All') }
                        clientApplications = @{ includeAgentIdServicePrincipals = @('All'); excludeAgentIdServicePrincipals = @($agent.id) } }
        grantControls = @{ operator = 'OR'; builtInControls = @('block') }
    }
    $was = @(Get-GraphAll -Path 'beta/identity/conditionalAccess/policies' | Where-Object { $_.displayName -eq $name })[0]
    if ($was) { Invoke-Graph -Method PATCH -Path "beta/identity/conditionalAccess/policies/$($was.id)" -Body $ca -What "$name ($($ca.state))" | Out-Null }
    else { Invoke-Graph -Method POST -Path 'beta/identity/conditionalAccess/policies' -Body $ca -What "$name ($($ca.state))" | Out-Null }
}

Write-Step 9 'The staff list, and how far one agent can reach'
Write-Portal 'agent registry and settings in the Microsoft 365 admin center, blast radius in Defender: guide Step 9.'
Write-Host "`nDone. Check it: .\verify.ps1 -TryBigKey"
