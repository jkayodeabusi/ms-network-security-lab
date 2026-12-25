<#
.SYNOPSIS
    T2·14 · the same campaign with GitHub's own feature. NEEDS GitHub Team or Enterprise, with Code Security. Only shows the request, unless you pass -Enable.
.DESCRIPTION
    Never run by this lab: our test org is on the Free plan, and GitHub answers 404 there. The fields come from GitHub's REST description.
    Limits: 1,000 alerts in one campaign, 10 open campaigns, one user as manager by API (or a team), default branch only.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $Enable, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $org = $cfg.Org
$a = @(Read-State $cfg 'alerts-first.json' | ForEach-Object { $_ } | Where-Object rule -eq $cfg.Class); if (-not $a) { throw 'Run scan.ps1 first.' }
$body = [ordered]@{
    name = $cfg.CampaignName; description = "One class of alert: $($cfg.Class). The guide and the test are in the issue."; team_managers = @($cfg.SecurityTeam)
    ends_at = (Get-Date).ToUniversalTime().AddDays($cfg.CampaignDays).ToString('yyyy-MM-ddT17:00:00Z'); generate_issues = $true
    code_scanning_alerts = @($a | Group-Object repo | ForEach-Object { @{ repository_id = (Invoke-GhApi -Path "repos/$org/$($_.Name)").id; alert_numbers = @($_.Group.number) } })
}
Write-Host "POST /orgs/<test-org>/campaigns"; $body | ConvertTo-Json -Depth 5 | ForEach-Object { $_ -replace '("repository_id":\s*)\d+', '$1<id>' } | Write-Host
$there = try { $null = Invoke-GhApi -Path "orgs/$org/campaigns"; $true } catch { $false }
Write-Host "campaigns in this org: $(if ($there) { 'available' } else { 'not available (GitHub answers 404)' })"
if (-not $Enable) { Write-Note 'nothing was sent. -Enable sends it'; return }
if (-not $there) { throw 'This org has no campaigns. It needs GitHub Team or Enterprise, with Code Security.' }
if ($PSCmdlet.ShouldProcess("$($a.Count) alerts", 'publish the campaign, notify everybody with write access, open an issue per repo')) { $r = Invoke-GhApi -Method POST -Path "orgs/$org/campaigns" -Body $body; Write-Ok "campaign $($r.number)" }
