<#
.SYNOPSIS
    T2·11 Step 7 (PAID, off by default) · a second person for every bypass, our own key format, validity checks and AI-detected passwords.
.DESCRIPTION
    Without -Enable it only shows what it would send. It has never been run: our test org is on the Free plan.
    COST: GitHub Secret Protection, 19 USD per active committer per month (checked 2026-12-24), on the Team or Enterprise plan.
    Blocking AI-detected passwords at push time is a preview and also uses AI credits. It's "disabled" in the JSON: set a hard budget first.
    Needs: gh with scopes repo, admin:org. The reviewers team must exist and must be visible (secret teams can't be used).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $Enable, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
$root = Split-Path -Parent $PSScriptRoot
$body = Get-Content (Join-Path $root 'security\secret-protection.config.json') -Raw | ConvertFrom-Json
$patterns = Get-Content (Join-Path $root "repos\$($cfg.Repo)\gates\patterns.json") -Raw | ConvertFrom-Json
if (-not $Enable) {
    Write-Host 'Would create this security configuration, attach it to the lab repo only, and add our own key format:'
    $body | ConvertTo-Json -Depth 6; $patterns | ConvertTo-Json -Depth 6
    Write-Host "`nNothing was sent. This is a paid product: read COST in this file's header, then use -Enable." -ForegroundColor Yellow; return
}
Assert-Gh -Scopes @('repo', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.Repo)"; $r = Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic
if (-not $r) { throw 'Run deploy.ps1 first.' }
if ((Invoke-GhApi -Path "orgs/$($cfg.Org)").plan.name -eq 'free') { throw 'This org is on the Free plan. Secret Protection needs Team or Enterprise. Nothing was changed.' }
$team = Invoke-GhApi -Path "orgs/$($cfg.Org)/teams/$($cfg.ReviewersTeam)" -AllowNotFound
if (-not $team) { throw "Create the team '$($cfg.ReviewersTeam)' first (visible, at least two people)." }
$body.secret_scanning_delegated_bypass_options.reviewers = @(@{ reviewer_id = $team.id; reviewer_type = 'TEAM' })
if (-not $PSCmdlet.ShouldProcess($repo, 'START PAID GitHub Secret Protection: about 19 USD per active committer per month')) { return }
$c = Invoke-GhApi -Method POST -Path "orgs/$($cfg.Org)/code-security/configurations" -Body $body
$null = Invoke-GhApi -Method POST -Path "orgs/$($cfg.Org)/code-security/configurations/$($c.id)/attach" -Body @{ scope = 'selected'; selected_repository_ids = @($r.id) }
$null = Invoke-GhApi -Method POST -Path "repos/$repo/secret-scanning/custom-patterns" -Body $patterns
Save-State $cfg 'paid.json' @{ configurationId = $c.id }
Write-Ok 'on, for the lab repo only. Next: turn on push protection for the custom pattern (guide G7), and stop paying with teardown.ps1'
