<#
.SYNOPSIS
    T2·11 · read-only. Sorts the org's secret scanning alerts into five piles, including the ones that were closed by the person who pushed.
.DESCRIPTION
    Needs: gh with scope security_events or repo, as an org owner or security manager. The answer never contains the keys (hide_secret).
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
$all = @(Invoke-GhApi -Path "orgs/$($cfg.Org)/secret-scanning/alerts?per_page=100&hide_secret=true" -Paginate | ForEach-Object { $_ })
Write-Host "$($all.Count) alerts, open and closed"
if (-not $all) { return }
$f = Join-Path $cfg.StateDir 'alerts.json'; ConvertTo-Json @($all) -Depth 8 | Set-Content $f -Encoding UTF8
& node (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\triage.mjs') $f
