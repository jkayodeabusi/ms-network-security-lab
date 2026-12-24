<#
.SYNOPSIS
    T2·01 Step 1 · read-only audit: who is in the org, how they got in, and what a member may do. REST + GraphQL.
.DESCRIPTION
    Works on any plan. SSO, SCIM and credential checks need GitHub Enterprise Cloud with SAML on the org and read SKIP otherwise.
    Writes state/audit-org.json. Needs: gh with scopes repo, admin:org. Changes nothing.
#>
[CmdletBinding()]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $T = New-ResultTable

Write-Step '1' "Audit $org (read-only)"
$o = Invoke-GhApi -Path "orgs/$org"
Add-Result $T '1' 'plan' 'INFO' "$($o.plan.name)"
Add-Result $T '1' 'two-factor required' 'INFO' "$($o.two_factor_requirement_enabled)"
foreach ($k in ($cfg.Baseline.Keys | Sort-Object)) {
    $want = $cfg.Baseline[$k]; $have = $o.$k
    Add-Result $T '1' $k 'INFO' "now '$have', baseline '$want'$(if ("$have" -ne "$want") { '  <- gap' })"
}

# GraphQL: roles in one call; REST would need one request per member
$q = 'query($org:String!,$after:String){organization(login:$org){membersWithRole(first:100,after:$after){totalCount pageInfo{hasNextPage endCursor} edges{role node{login}}}}}'
$members = @(); $after = $null
do {
    $gargs = @('api', 'graphql', '-f', "query=$q", '-F', "org=$org"); if ($after) { $gargs += @('-f', "after=$after") }
    $page = ((Invoke-Native { & gh @gargs }) -join "`n" | ConvertFrom-Json).data.organization.membersWithRole
    $members += @($page.edges); $after = $page.pageInfo.endCursor
} while ($page.pageInfo.hasNextPage)
$owners = @($members | Where-Object role -eq 'ADMIN')
Add-Result $T '1' 'members / owners' 'INFO' "$($members.Count) / $($owners.Count)"
$outside = @(Invoke-GhApi -Path "orgs/$org/outside_collaborators?per_page=100" -Paginate | ForEach-Object { $_ })
Add-Result $T '1' 'outside collaborators' 'INFO' "$($outside.Count)"

$creds = $null
try { $creds = @(Invoke-GhApi -Path "orgs/$org/credential-authorizations?per_page=100" -Paginate | ForEach-Object { $_ }) } catch { }
if ($null -eq $creds) { Add-Result $T '1' 'credentials authorized through SSO' 'SKIP' 'needs GHEC with SAML SSO on the org' }
else { Add-Result $T '1' 'credentials authorized through SSO' 'INFO' "$($creds.Count)" }

[ordered]@{ taken = (Get-Date).ToString('o'); plan = $o.plan.name; members = @($members | ForEach-Object { $_.node.login })
            owners = $owners.Count; outside = $outside.Count } | ConvertTo-Json -Depth 5 |
    Set-Content -Path (Join-Path $cfg.StateDir 'audit-org.json') -Encoding UTF8
$null = Show-Results $T (Join-Path $cfg.StateDir 'audit-org.txt')
