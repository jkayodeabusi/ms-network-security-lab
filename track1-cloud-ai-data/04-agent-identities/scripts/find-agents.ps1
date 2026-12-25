<#
.SYNOPSIS
    T1·04 · Step 1 · Lists the AI agents in the tenant and who answers for each one. It only reads.

.DESCRIPTION
    Two kinds of agent live in a tenant:
      - Agent identities. Entra knows they are agents, and lists them by type.
      - Plain apps that are really agents. Entra can't tell. This script guesses from the name (AgentNameHints in
        config.psd1), so treat that half as a list to check, not as the truth. An agent called "Project Falcon" won't show.
    -LabOnly shows only this lab's objects (for screenshots).

.EXAMPLE
    .\find-agents.ps1
#>
[CmdletBinding()]
param([switch] $LabOnly)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -ReadOnly
Write-Step 1 'Which agents work here, and who answers for them?'

$graphSp = @(Get-GraphAll -Path "v1.0/servicePrincipals?`$filter=appId eq '$script:GraphAppId'")[0]
$roleName = @{}; foreach ($r in $graphSp.appRoles) { $roleName[$r.id] = $r.value }
function Get-Keys { param([string] $Id)
    return @(Get-GraphAll -Path "v1.0/servicePrincipals/$Id/appRoleAssignments" | ForEach-Object { if ($_.resourceId -eq $graphSp.id) { $roleName[$_.appRoleId] } else { 'another API' } }) }

$rows = @()
$agents = @(Get-GraphAll -Path 'v1.0/servicePrincipals/microsoft.graph.agentIdentity')
if ($LabOnly) { $agents = @($agents | Where-Object { $_.displayName -like "$($cfg.Prefix) *" }) }
foreach ($a in $agents) {
    $people = Get-LivingSponsors -AgentObjectId $a.id
    $rows += [pscustomobject]@{ Agent = $a.displayName; Kind = 'agent identity'; On = $a.accountEnabled
        Keys = @(Get-Keys $a.id) + @(Get-AgentGrants -AgentObjectId $a.id | ForEach-Object { "$($_.scope)".Trim() -split ' ' } | Where-Object { $_ } | ForEach-Object { "$_ (as an account)" })
        Answers = $(if ($null -eq $people) { 'check in the portal' } elseif ($people.Count) { "$($people.Count) sponsor(s)" } else { 'NOBODY' }) }
}
$hint = ($cfg.AgentNameHints | ForEach-Object { [regex]::Escape($_) }) -join '|'
# Only apps this tenant owns. Blueprints are not agents, so they're left out.
$blueprints = @(Get-GraphAll -Path 'v1.0/applications/microsoft.graph.agentIdentityBlueprint').appId
$plain = @(Get-GraphAll -Path "v1.0/applications?`$select=id,appId,displayName&`$top=999" | Where-Object { $_.displayName -match $hint -and $_.appId -notin $blueprints })
if ($LabOnly) { $plain = @($plain | Where-Object { $_.displayName -like "$($cfg.Prefix) *" }) }
foreach ($p in $plain) {
    $sp = @(Get-GraphAll -Path "v1.0/servicePrincipals?`$filter=appId eq '$($p.appId)'")[0]
    if (-not $sp -or $sp.'@odata.type' -match 'agentIdentity' -or $sp.id -in $agents.id) { continue }
    $owners = @(Get-GraphAll -Path "v1.0/applications/$($p.id)/owners" | Where-Object { $_.accountEnabled -ne $false })
    $rows += [pscustomobject]@{ Agent = $p.displayName; Kind = 'plain app'; On = $sp.accountEnabled; Keys = Get-Keys $sp.id
        Answers = $(if ($owners.Count) { "$($owners.Count) owner(s)" } else { 'NOBODY' }) }
}
foreach ($r in $rows) {
    $big = @($r.Keys | Where-Object { ($_ -replace ' \(as an account\)$') -in $script:BigSiteKeys })
    $risk = if ($r.On -and $big -and $r.Answers -eq 'NOBODY') { 'HIGH' } elseif ($r.On -and ($big -or $r.Answers -eq 'NOBODY')) { 'CHECK' } else { 'ok' }
    $r | Add-Member Risk $risk
}
foreach ($r in $rows | Sort-Object @{ e = { @{ HIGH = 0; CHECK = 1; ok = 2 }[$_.Risk] } }, Agent) {
    Write-Host ("  {0,-5} {1}" -f $r.Risk, $r.Agent) -ForegroundColor @{ HIGH = 'Red'; CHECK = 'Yellow'; ok = 'Green' }[$r.Risk]
    Write-Host ("        {0} · {1} · answers for it: {2} · keys: {3}" -f $r.Kind, $(if ($r.On) { 'on' } else { 'switched off' }), $r.Answers, $(if ($r.Keys) { $r.Keys -join ', ' } else { 'none' }))
}
Write-Host "`n  $(@($rows | Where-Object Kind -eq 'agent identity').Count) agent identities, $(@($rows | Where-Object Kind -eq 'plain app').Count) plain apps that look like agents (by name only)."
