<#
.SYNOPSIS
    T2·02 · reads the repo back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing. Needs: gh with scope repo.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
$repo = "$($cfg.Org)/$($cfg.Repo)"; $T = New-ResultTable
function Read-State([string] $n) { $f = Join-Path $cfg.StateDir $n; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

$ownerErrors = @((Invoke-GhApi -Path "repos/$repo/codeowners/errors").errors | Where-Object { $_ })
Add-Bool '2' 'CODEOWNERS has no errors' (-not $ownerErrors) "$($ownerErrors.Count) error(s)"

# What GitHub enforces on main right now, from every ruleset together
$rules = @(Invoke-GhApi -Path "repos/$repo/rules/branches/main" | ForEach-Object { $_ })
foreach ($rule in 'deletion', 'non_fast_forward', 'required_linear_history') { Add-Bool '3' "main: $rule" ($rules.type -contains $rule) }
$p = @($rules | Where-Object type -eq 'pull_request')[0].parameters
Add-Bool '3' 'main: review by a code owner' ($p.required_approving_review_count -ge 1 -and $p.require_code_owner_review) "approvals $($p.required_approving_review_count)"
Add-Bool '3' 'main: last push needs another person' $p.require_last_push_approval
Add-Bool '3' 'main: new commits dismiss approvals' $p.dismiss_stale_reviews_on_push
$c = @($rules | Where-Object type -eq 'required_status_checks')[0].parameters.required_status_checks
Add-Bool '4' "main: check 'test' required, only from GitHub Actions" (@($c | Where-Object { $_.context -eq 'test' -and $_.integration_id }).Count -eq 1)
Add-Bool '5' 'main: merge queue' ($rules.type -contains 'merge_queue')
if ($cfg.EnableSignedCommits) { Add-Bool '3' 'main: signed commits' ($rules.type -contains 'required_signatures') } else { Add-Result $T '3' 'main: signed commits' 'SKIP' 'EnableSignedCommits is off' }

$all = @(Invoke-GhApi -Path "repos/$repo/rulesets" | ForEach-Object { $_ })
Add-Bool '3' 'release tags protected' (@($all | Where-Object { $_.name -eq 'release-tags' -and $_.enforcement -eq 'active' }).Count -eq 1)
Add-Result $T '6' 'push rules / org ruleset' $(if ($cfg.EnablePushRules -or $cfg.EnableOrgRuleset) { 'INFO' } else { 'SKIP' }) 'need GitHub Team or Enterprise Cloud'

$pr = Read-State 'proofs.json'
if (-not $pr) { Add-Result $T '7' 'rules proven by trying' 'SKIP' 'prove-rules.ps1 not run' }
else {
    foreach ($x in $pr.proofs) { Add-Bool '7' "$($x.try): refused" $x.refused $x.answer }
    Add-Bool '7' "CI fails on the PR that removes the fix" ($pr.ci -eq 'failure') "merge state $($pr.mergeState), review $($pr.review)"
}
$want = @{ Before = @($true, $false); After = @($false, $true); Bypass = @($true, $false) }
foreach ($k in 'Before', 'After', 'Bypass') {
    $b = Read-State "break-it-$k.json"
    if (-not $b) { Add-Result $T '8' "force-push, phase $k" 'SKIP' "break-it.ps1 -Phase $k not run"; continue }
    Add-Bool '8' "force-push, phase $k" ($b.pushed -eq $want[$k][0] -and $b.fixOnMainAfter -eq $want[$k][1]) "pushed $($b.pushed), fix still on main $($b.fixOnMainAfter)"
}
$by = @(foreach ($r in $all) { (Invoke-GhApi -Path "repos/$repo/rulesets/$($r.id)").bypass_actors | Where-Object { $_ } })
Add-Bool '9' 'nobody on a bypass list' (-not $by) "$($by.Count) actor(s)"
exit (Show-Results $T (Join-Path $cfg.StateDir 'verify.txt'))
