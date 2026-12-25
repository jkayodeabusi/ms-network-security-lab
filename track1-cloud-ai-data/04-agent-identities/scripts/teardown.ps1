<#
.SYNOPSIS
    T1·04 · Removes everything the lab made. Asks before it starts.

.DESCRIPTION
      1. The Conditional Access policy (only if you built Step 8).
      2. The agent's account, the agent identity, the blueprint principal, the blueprint, the old app. Each one by itself: Microsoft's pages
         disagree on whether deleting a blueprint also deletes its agents, so this doesn't rely on it.
      3. The three Microsoft 365 groups. Their SharePoint sites and sample files go with them.
      4. The test users and the resource group.
    The inactivity policy is a tenant setting you turned on by hand, so it stays: guide, Teardown.
    Deleted Entra objects sit in the recycle bin for 30 days, then go for good.

.EXAMPLE
    .\teardown.ps1 -WhatIf
    .\teardown.ps1
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg
az account set --subscription $cfg.SubscriptionId | Out-Null
if (-not $WhatIfPreference) {
    if (-not $PSCmdlet.ShouldProcess("the $($cfg.Prefix) agents, blueprint, 3 groups with their sites and files, test users, $($cfg.ResourceGroup)", 'delete')) { return }
    $ConfirmPreference = 'None'   # one clear question, not twenty
}

# 1 · Conditional Access
if ($cfg.EnableAgentCa) {
    Get-GraphAll -Path 'beta/identity/conditionalAccess/policies' | Where-Object { $_.displayName -eq "$($cfg.Prefix) $script:CaName" } |
        ForEach-Object { Invoke-Graph -Method DELETE -Path "beta/identity/conditionalAccess/policies/$($_.id)" -What $_.displayName | Out-Null }
}

# 2 · Agents, children first: the account, the agent identity, then its blueprint
$account = Get-AgentAccount
if ($account) { Invoke-Graph -Method DELETE -Path "v1.0/users/$($account.id)" -What $account.displayName | Out-Null }
$agent = Get-Agent
if ($agent) { Invoke-Graph -Method DELETE -Path "v1.0/servicePrincipals/$($agent.id)/microsoft.graph.agentIdentity" -What $agent.displayName | Out-Null }
$bpSp = Get-OneByName -Path 'servicePrincipals' -Name $script:BlueprintName
if ($bpSp) { Invoke-Graph -Method DELETE -Path "v1.0/servicePrincipals/$($bpSp.id)" -What 'blueprint principal' | Out-Null }
$bp = Get-Blueprint
if ($bp) { Invoke-Graph -Method DELETE -Path "v1.0/applications/$($bp.id)/microsoft.graph.agentIdentityBlueprint" -What $bp.displayName | Out-Null }
$old = Get-OneByName -Path 'applications' -Name $script:OldAppName
if ($old) { Invoke-Graph -Method DELETE -Path "v1.0/applications/$($old.id)" -What $old.displayName | Out-Null }

# 3 · Groups, with their sites
foreach ($g in $script:SponsorGroup, $script:LoansGroup, $script:BoardGroup) {
    $x = Get-OneByName -Path 'groups' -Name $g
    if ($x) { Invoke-Graph -Method DELETE -Path "v1.0/groups/$($x.id)" -What "$($x.displayName) (group and site)" | Out-Null }
}

# 4 · Test users and Azure
foreach ($u in @($cfg.SponsorUsers) + $cfg.SoloSponsor + $cfg.Builder) {
    $x = Get-UserByUpn -Upn "$($u.Alias)@$($cfg.UpnSuffix)"
    if ($x) { Invoke-Graph -Method DELETE -Path "v1.0/users/$($x.id)" -What "test user $($u.Alias)" | Out-Null }
}
if ((az group exists --name $cfg.ResourceGroup) -eq 'true' -and $PSCmdlet.ShouldProcess("resource group $($cfg.ResourceGroup)", 'delete')) {
    az group delete --name $cfg.ResourceGroup --yes --only-show-errors
}
Write-Portal 'the default inactivity policy stays on until you turn it off (guide, Teardown).'
Write-Host 'Teardown finished. Delete state/ too before you run the lab again.'
