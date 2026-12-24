<#
.SYNOPSIS
    T2·01 Step 9 · read-only: finds people who are disabled in Entra (or unknown to it) and still have access to the org.
.DESCRIPTION
    Compares state/roster.csv (github_login, upn, account_enabled) with the org's live members and, on GHEC with SAML,
    their authorized tokens and SSH keys. With SCIM working this list is empty. Exit code 1 if anyone is found, so you
    can schedule it. Needs: gh with scopes repo, admin:org.
#>
[CmdletBinding()]
param([string] $RosterPath, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot '_leaver.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
if (-not $RosterPath) { $RosterPath = Join-Path $cfg.StateDir $cfg.RosterFile }
if (-not (Test-Path $RosterPath)) { throw "No roster at $RosterPath. See guide G9 for the export, or copy tests/fixtures/roster.csv to see the format." }

Write-Step '9' "Leavers with access to $($cfg.Org)"
$members = @(Invoke-GhApi -Path "orgs/$($cfg.Org)/members?per_page=100" -Paginate | ForEach-Object { $_ } | ForEach-Object { $_.login })
$creds = @(); $credNote = 'credential list: needs GHEC with SAML SSO'
try { $creds = @(Invoke-GhApi -Path "orgs/$($cfg.Org)/credential-authorizations?per_page=100" -Paginate | ForEach-Object { $_ }); $credNote = "$($creds.Count) authorized credentials read" } catch { }
$found = @(Compare-Roster -Roster @(Import-Csv $RosterPath) -Members $members -Credentials $creds)
Write-Note "$($members.Count) members read; $credNote"
@{ ran = (Get-Date).ToString('o'); members = $members.Count; findings = $found.Count } | ConvertTo-Json |
    Set-Content -Path (Join-Path $cfg.StateDir 'leaver-audit.json') -Encoding UTF8
if (-not $found) { Write-Ok 'every member is an enabled person in Entra'; exit 0 }
$found | Format-Table -AutoSize | Out-String | Write-Host
Write-Host "$($found.Count) account(s) to remove. This script never removes anyone: fix the source (SCIM), then the account." -ForegroundColor Yellow
exit 1
