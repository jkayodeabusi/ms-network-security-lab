<#
.SYNOPSIS
    T2·02 Steps 3-6 · creates or updates the rulesets in rulesets/*.json. The JSON files are the source of truth.
.DESCRIPTION
    Matches by name, so running it again puts back anything someone changed by hand, including the empty bypass list.
    Needs: gh with scope repo (plus admin:org if EnableOrgRuleset).
.EXAMPLE
    ./apply-rulesets.ps1 -WhatIf
    ./apply-rulesets.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $repo = "$org/$($cfg.Repo)"; $dir = Join-Path (Split-Path -Parent $PSScriptRoot) 'rulesets'
if (-not (Get-LabRepo -Org $org -Name $cfg.Repo -Topic $cfg.Topic)) { throw "$repo not found. Run deploy.ps1 first." }

function Set-Ruleset([string] $File, [string] $Base) {
    $body = Get-Content (Join-Path $dir $File) -Raw | ConvertFrom-Json
    $have = @(Invoke-GhApi -Path "$Base/rulesets" | ForEach-Object { $_ } | Where-Object name -eq $body.name)[0]
    if (-not $PSCmdlet.ShouldProcess("$Base · $($body.name)", $(if ($have) { 'update ruleset' } else { 'create ruleset' }))) { return }
    if ($have) { $r = Invoke-GhApi -Method PUT -Path "$Base/rulesets/$($have.id)" -Body $body }
    else { $r = Invoke-GhApi -Method POST -Path "$Base/rulesets" -Body $body }
    Write-Ok "$($r.name): $($r.enforcement), $(@($r.rules).Count) rule(s), $(@($r.bypass_actors | Where-Object { $_ }).Count) bypass"
}

Write-Step '3-5' "Rulesets on $repo"
$files = @($cfg.Rulesets); if ($cfg.EnableSignedCommits) { $files += 'signed-commits.json' }; if ($cfg.EnablePushRules) { $files += 'push-rules.json' }
foreach ($f in $files) { Set-Ruleset $f "repos/$repo" }
if ($cfg.EnableOrgRuleset) { Write-Step '6' "Org ruleset on $org (every repository)"; Set-Ruleset 'org-baseline.json' "orgs/$org" }
else { Write-Note 'org ruleset off (EnableOrgRuleset): needs GitHub Team or Enterprise Cloud' }
