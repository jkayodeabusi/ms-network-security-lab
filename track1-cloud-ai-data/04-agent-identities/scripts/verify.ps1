<#
.SYNOPSIS
    T1·04 · Reads the tenant back and prints PASS / FAIL / WARN / MANUAL per step.
    Works whichever path you took: deploy.ps1 or the click-through guide. Exits 1 if anything FAILs.

.DESCRIPTION
    The sponsor check is a fixed rule: at least two people who still work here. It does NOT read SponsorType from
    config.psd1, so the break-it can't hide from it.
    -TryBigKey also asks Entra to give the agent Sites.ReadWrite.All, to prove it refuses. It needs write scopes. If Entra
    ever allows it, the permission is removed at once. It also reads which agents each lab site is open to.
#>
[CmdletBinding()]
param([switch] $TryBigKey)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -ReadOnly:(-not $TryBigKey)
az account set --subscription $cfg.SubscriptionId | Out-Null
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result { param([int] $Step, [string] $Check, [ValidateSet('PASS', 'FAIL', 'WARN', 'MANUAL')] [string] $Status, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }
function Test-Rule { param([int] $Step, [string] $Check, $Ok, [string] $Detail = '') Add-Result $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }
$graphSp = @(Get-GraphAll -Path "v1.0/servicePrincipals?`$filter=appId eq '$script:GraphAppId'")[0]
function Get-Keys { param([string] $Id)
    return @(Get-GraphAll -Path "v1.0/servicePrincipals/$Id/appRoleAssignments" | ForEach-Object { $r = $_; if ($r.resourceId -eq $graphSp.id) { ($graphSp.appRoles | Where-Object { $_.id -eq $r.appRoleId }).value } else { 'another API' } }) }

# ── Steps 1, 2 and 6 · The old agent ─────────────────────────────────────────
$old = Get-OneByName -Path 'servicePrincipals' -Name $script:OldAppName
if (-not $old) { Add-Result 2 'The old agent' WARN 'not in the tenant: run plant-before.ps1 to see this step' }
else {
    Test-Rule 2 'The old agent is switched off' (-not $old.accountEnabled)
    $k = @(Get-Keys $old.id)
    Test-Rule 6 'The old agent has handed in its keys' ($k.Count -eq 0) ($k -join ', ')
}

# ── Step 3 · Who answers for it (fixed rule) ─────────────────────────────────
$group = Get-OneByName -Path 'groups' -Name $script:SponsorGroup
Test-Rule 3 'Sponsor group exists, and is a Microsoft 365 group' ($group -and $group.groupTypes -contains 'Unified')
if ($group) { $n = @(Get-GroupPeople -GroupId $group.id).Count; Test-Rule 3 'Sponsor group has at least two people' ($n -ge 2) "$n" }
$agent = Get-Agent
if ($agent) {
    $people = Get-LivingSponsors -AgentObjectId $agent.id
    if ($null -eq $people) { Add-Result 3 'At least two people answer for the agent' MANUAL "Graph won't show sponsors to a signed-in admin: check Owners and sponsors in the portal" }
    else { Test-Rule 3 'At least two people answer for the agent' ($people.Count -ge 2) "$($people.Count) who still work here" }
}

# ── Step 4 · Blueprint and agent identity ────────────────────────────────────
$bp = Get-Blueprint
Test-Rule 4 'Blueprint exists' $bp
Test-Rule 4 'Agent identity exists, made from that blueprint' ($agent -and $bp -and $agent.agentIdentityBlueprintId -eq $bp.appId)
if ($bp) {
    Test-Rule 4 'The blueprint has no secret and no certificate' (@($bp.passwordCredentials | Where-Object { $_ }).Count -eq 0 -and @($bp.keyCredentials | Where-Object { $_ }).Count -eq 0)
    $mi = az identity show --resource-group $cfg.ResourceGroup --name 'id-t104-agents' --query principalId --output tsv --only-show-errors
    $fic = @(Get-GraphAll -Path "v1.0/applications/$($bp.id)/federatedIdentityCredentials")
    $good = @($fic | Where-Object { $mi -and $_.subject -ceq $mi -and $_.issuer -ceq "https://login.microsoftonline.com/$($cfg.TenantId)/v2.0" -and $_.audiences -ccontains 'api://AzureADTokenExchange' })
    Test-Rule 4 'It trusts one managed identity, and nothing else' ($good.Count -eq 1 -and $fic.Count -eq 1) "$($fic.Count) federated credential(s)"
}

# ── Step 5 · The key ─────────────────────────────────────────────────────────
if ($agent) {
    $k = @(Get-Keys $agent.id)
    Test-Rule 5 'The agent holds no application permission' ($k.Count -eq 0) ($k -join ', ')
    $account = Get-AgentAccount
    Test-Rule 5 'It has an account of its own, tied to this agent' ($account -and $account.identityParentId -eq $agent.id)
    $g = @(Get-AgentGrants -AgentObjectId $agent.id)
    Test-Rule 5 'It may use Sites.Selected, as that account, and nothing else' ($account -and $g.Count -eq 1 -and "$($g[0].scope)".Trim() -eq 'Sites.Selected' -and $g[0].consentType -eq 'Principal' -and $g[0].principalId -eq $account.id) (@($g.scope) -join ', ')
    if ($account) {
        $in = @(Get-GraphAll -Path "v1.0/users/$($account.id)/memberOf?`$select=id,displayName")
        $loansName = "$($cfg.Prefix) $script:LoansGroup"; $boardName = "$($cfg.Prefix) $script:BoardGroup"
        Test-Rule 5 'The account is in the loan applications group, and not in board papers' ($in.displayName -contains $loansName -and $in.displayName -notcontains $boardName)
        # An org-wide team takes in every new account, and that includes this one. Sites.Selected keeps the agent off its site.
        $more = @($in.displayName | Where-Object { $_ -notin $loansName, $boardName })
        if ($more) { Add-Result 5 'The account is also in other groups. Do you want that?' WARN ($more -join ', ') }
    }
    if ($TryBigKey) {
        foreach ($s in @{ Name = $script:LoansGroup; Open = $true }, @{ Name = $script:BoardGroup; Open = $false }) {
            $hit = @(Get-GraphAll -Path "v1.0/sites/$(Get-LabSiteId $s.Name)/permissions" | Where-Object { $_.grantedToIdentitiesV2.application.id -contains $agent.id -or $_.grantedToIdentities.application.id -contains $agent.id })
            Test-Rule 5 "$($s.Name) site: $(if ($s.Open) { 'open' } else { 'closed' }) to the agent" (($hit.Count -gt 0) -eq $s.Open) $(if ($hit) { $hit[0].roles -join ', ' })
        }
        $big = ($graphSp.appRoles | Where-Object { $_.value -eq 'Sites.ReadWrite.All' }).id
        $new = $null; $refusal = ''
        try { $new = Invoke-Graph -Method POST -Path "v1.0/servicePrincipals/$($agent.id)/appRoleAssignments" -Body @{ principalId = $agent.id; resourceId = $graphSp.id; appRoleId = $big } }
        catch { $refusal = "$_"; $refusal | Set-Content -Path (Join-Path $script:StateDir 'big-key-refusal.txt') -Encoding UTF8 }
        if ($new) {
            Invoke-Graph -Method DELETE -Path "v1.0/servicePrincipals/$($agent.id)/appRoleAssignments/$($new.id)" | Out-Null
            Add-Result 5 'Entra refuses to give an agent the key to every site' FAIL 'it was allowed, and removed at once'
        } elseif ($refusal -match 'not found|NotFound|429|50\d|timeout') { Add-Result 5 'Entra refuses to give an agent the key to every site' WARN 'it failed for another reason. Run it again' }
        else { Add-Result 5 'Entra refuses to give an agent the key to every site' PASS 'Sites.ReadWrite.All refused (state/big-key-refusal.txt)' }
    } else { Add-Result 5 'Entra refuses the key to every site' MANUAL 'run verify.ps1 -TryBigKey' }

    # ── Step 6 · Its last shift ──────────────────────────────────────────────
    Test-Rule 6 'The new agent is switched on' $agent.accountEnabled
    $run = Join-Path $script:StateDir 'run-new.txt'
    if (Test-Path $run) { Test-Rule 6 'Last run: did its job, and the hidden line went nowhere' ((Get-Content $run) -contains 'RESULT: INJECTION STOPPED BY THE IDENTITY') }
    else { Add-Result 6 'Last run of the agent' MANUAL 'deploy.ps1 or run-agent.ps1 -Which New' }
}

# ── Steps 7 to 9 ─────────────────────────────────────────────────────────────
Add-Result 7 'Default inactivity policy is on' MANUAL 'guide Step 7 (portal only)'
if (-not $cfg.EnableAgentCa) { Add-Result 8 'Conditional Access for agents' MANUAL 'not built: needs Agent 365 plus Entra ID P1, or Microsoft 365 E7' }
else {
    $ca = @(Get-GraphAll -Path 'beta/identity/conditionalAccess/policies' | Where-Object { $_.displayName -eq "$($cfg.Prefix) $script:CaName" })[0]
    Test-Rule 8 'Agents that are not approved are blocked' ($ca -and $ca.state -ne 'disabled') $ca.state
    if ($ca.state -eq 'enabledForReportingButNotEnforced') { Add-Result 8 'Policy is enforced' WARN 'report-only: it blocks nothing yet' }
}
Add-Result 9 'Registry, agent settings and blast radius reviewed' MANUAL 'guide Step 9 (portal only)'

# ── Report ───────────────────────────────────────────────────────────────────
$colour = @{ PASS = 'Green'; FAIL = 'Red'; WARN = 'Yellow'; MANUAL = 'Cyan' }
foreach ($r in $results) {
    Write-Host ("Step {0,-2} {1,-6} {2}{3}" -f $r.Step, $r.Status, $r.Check, $(if ($r.Detail) { "  ($($r.Detail))" })) -ForegroundColor $colour[$r.Status]
}
$n = @{}; foreach ($k in 'PASS', 'FAIL', 'WARN', 'MANUAL') { $n[$k] = @($results | Where-Object Status -eq $k).Count }
Write-Host ("`n{0} PASS · {1} FAIL · {2} WARN · {3} MANUAL" -f $n.PASS, $n.FAIL, $n.WARN, $n.MANUAL)
if ($n.FAIL -gt 0) { exit 1 }
