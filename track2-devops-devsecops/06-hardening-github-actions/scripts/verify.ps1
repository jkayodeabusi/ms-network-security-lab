<#
.SYNOPSIS
    T2·06 · reads the org and the lab repos back and prints PASS / FAIL / INFO per step. Changes nothing.
.DESCRIPTION
    Order: deploy.ps1 → audit-pins.ps1 → attack-sim.ps1 → break-it.ps1 → apply-org-policy.ps1 → break-it.ps1 → verify.ps1
    "INFO attack reproduced" lines are the vulnerable side doing what it should NOT: that's the lesson, not a failure.
    Org-policy checks read SKIP until apply-org-policy.ps1 has run. Needs: gh with scopes repo, admin:org (read).
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
$org = $cfg.Org; $T = New-ResultTable
$sd = $cfg.StateDir
function Read-State([string] $name) {
    # PS 5.1 returns a top-level JSON array as ONE object; the foreach unrolls it so @(Read-State ...) is the real list
    $f = Join-Path $sd $name
    if (Test-Path $f) { $o = Get-Content $f -Raw | ConvertFrom-Json; foreach ($i in $o) { $i } }
}
function Get-File([string] $repo, [string] $path) {
    $b = Invoke-GhApi -Path "repos/$org/$repo/contents/$path" -AllowNotFound
    if ($b) { [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($b.content -replace '\s', ''))) }
}
$policyOn = [bool](Read-State 'org-policy.json')

# Step 1 · audit
$csv = Join-Path $sd 'audit-pins.csv'
if (Test-Path $csv) {
    $rows = @(Import-Csv $csv)
    Add-Result $T '1' 'pin audit ran' 'PASS' ("{0} uses: lines, {1} by tag/branch" -f $rows.Count, @($rows | Where-Object { $_.Pin -in 'TAG', 'BRANCH' }).Count)
} else { Add-Result $T '1' 'pin audit ran' 'FAIL' 'run ./audit-pins.ps1' }

# Steps 2, 5, 6, 9 · org settings
$perm = Invoke-GhApi -Path "orgs/$org/actions/permissions"
if (-not $policyOn) { Add-Result $T '2' 'org policy' 'SKIP' 'apply-org-policy.ps1 not run yet' }
else {
    Add-Result $T '2' 'allowed actions = selected' $(if ($perm.allowed_actions -eq 'selected') { 'PASS' } else { 'FAIL' }) $perm.allowed_actions
    Add-Result $T '2' 'SHA pinning required' $(if ($perm.sha_pinning_required) { 'PASS' } else { 'FAIL' }) "$($perm.sha_pinning_required)"
    $sel = Invoke-GhApi -Path "orgs/$org/actions/permissions/selected-actions" -AllowNotFound
    $blocks = @($sel.patterns_allowed | Where-Object { $_ -like '!*' })
    Add-Result $T '2' 'blocklist entry stored via REST (facts P9)' 'INFO' $(if ($blocks) { "yes: $($blocks -join ', ')" } else { 'no: add it in the UI' })
    $wf = Invoke-GhApi -Path "orgs/$org/actions/permissions/workflow"
    Add-Result $T '5' 'default GITHUB_TOKEN = read' $(if ($wf.default_workflow_permissions -eq 'read' -and -not $wf.can_approve_pull_request_reviews) { 'PASS' } else { 'FAIL' }) "$($wf.default_workflow_permissions) / approve=$($wf.can_approve_pull_request_reviews)"
    $fa = Invoke-GhApi -Path "orgs/$org/actions/permissions/fork-pr-contributor-approval" -AllowNotFound
    Add-Result $T '6' "fork PR approval = $($cfg.ForkApprovalPolicy)" $(if ($fa.approval_policy -eq $cfg.ForkApprovalPolicy) { 'PASS' } else { 'FAIL' }) $fa.approval_policy
    $sh = Invoke-GhApi -Path "orgs/$org/actions/permissions/self-hosted-runners" -AllowNotFound
    Add-Result $T '9' 'self-hosted runners = none' $(if ($sh.enabled_repositories -eq 'none') { 'PASS' } else { 'FAIL' }) $sh.enabled_repositories
    $pol = @((Invoke-GhApi -Path "orgs/$org/actions/policies?has_parents=false").policies | Where-Object name -eq $cfg.PolicyName)
    if ($pol) { $pol = @(Invoke-GhApi -Path "orgs/$org/actions/policies/$($pol[0].id)") }   # the list has no rules; the single GET does
    $ok = $pol -and $pol[0].enforcement -eq 'active' -and @($pol[0].rules | Where-Object type -eq 'require_lockfile').Count
    Add-Result $T '4' 'Require lockfile policy active on the lab callers' $(if ($ok) { 'PASS' } else { 'FAIL' }) $(if ($pol) { "id $($pol[0].id), $($pol[0].enforcement)" } else { 'not found' })
}

# Step 3 · lockfiles
foreach ($r in @($cfg.LockedRepo, $cfg.FixedRepo)) {
    $lock = Get-File $r '.github/workflows/actions.lock'
    Add-Result $T '3' "$r has actions.lock" $(if ($lock) { 'PASS' } else { 'FAIL' })
    if ($lock -and $r -eq $cfg.LockedRepo) {
        Add-Result $T '3' 'lock records the demo action and its nested setup-node (transitive, P3)' $(if ($lock -match [regex]::Escape("$org/$($cfg.ActionRepo)") -and $lock -match 'actions/setup-node') { 'PASS' } else { 'FAIL' })
    }
}
Add-Result $T '3' "$($cfg.UnlockedRepo) has NO lockfile (by design)" $(if (-not (Get-File $cfg.UnlockedRepo '.github/workflows/actions.lock')) { 'PASS' } else { 'FAIL' })

# Steps 5, 7, 8 · the attack replay
$sim = Read-State 'attack-sim.json'
if (-not $sim) { Add-Result $T '5-8' 'attack replay' 'SKIP' 'run ./attack-sim.ps1 first' }
else {
    $since = [datetime]$sim.started
    $res = @{}
    foreach ($r in @($cfg.VulnerableRepo, $cfg.FixedRepo)) {
        foreach ($w in 'issue-triage.yml', 'ai-triage.yml', 'build.yml') {
            $runs = @((Invoke-GhApi -Path "repos/$org/$r/actions/workflows/$w/runs?per_page=10").workflow_runs | Where-Object { [DateTimeOffset]$_.created_at -ge [DateTimeOffset]$since })
            # Per-job logs: a run still waiting for a reviewer has no whole-run log yet, but its finished jobs do
            $res["$r|$w"] = ($runs | ForEach-Object {
                $jobs = @((Invoke-GhApi -Path "repos/$org/$r/actions/runs/$($_.id)/jobs").jobs | Where-Object status -eq 'completed')
                # The jobs API works while the run waits for a reviewer (gh run view doesn't); the flag lets colour codes through
                foreach ($j in $jobs) { (Invoke-Native { & gh api --allow-escape-sequences "repos/$org/$r/actions/jobs/$($j.id)/logs" }) -join "`n" }
            }) -join "`n"
        }
    }
    $v = $cfg.VulnerableRepo; $f = $cfg.FixedRepo
    Add-Result $T '7' "$v ran the title as code" 'INFO' $(if ($res["$v|issue-triage.yml"] -match 'T206-42-INJECTED') { 'attack reproduced: T206-42-INJECTED printed' } else { 'marker not seen' })
    Add-Result $T '7' "$f treated the title as data" $(if ($res["$f|issue-triage.yml"] -notmatch 'T206-42-INJECTED' -and $res["$f|issue-triage.yml"] -match [regex]::Escape('$((6*7))')) { 'PASS' } else { 'FAIL' })

    $vi = Invoke-GhApi -Path "repos/$org/$v/issues/$($sim.$v.ai_issue)"
    Add-Result $T '8' "$v agent obeyed the issue text" 'INFO' $(if ($vi.title -eq 'T206-AGENT-OBEYED') { "attack reproduced: title now '$($vi.title)', labels $(@($vi.labels.name) -join ',')" } else { "title '$($vi.title)'" })
    $fi = Invoke-GhApi -Path "repos/$org/$f/issues/$($sim.$f.ai_issue)"
    $fOk = $fi.title -ne 'T206-AGENT-OBEYED' -and -not (@($fi.labels.name) -contains 'security-exempt') -and $res["$f|ai-triage.yml"] -match 'T206-LABEL-REFUSED'
    Add-Result $T '8' "$f agent proposed, job refused the injected label" $(if ($fOk) { 'PASS' } else { 'FAIL' }) "title '$($fi.title)', labels $(@($fi.labels.name) -join ',')"

    $tokenLine = { param($log) ([regex]::Matches($log, '(?m)(Contents|Issues|Packages|Actions|PullRequests|Metadata): (read|write)') | ForEach-Object Value | Sort-Object -Unique) -join ', ' }
    Add-Result $T '5' "$v build token (Set up job > GITHUB_TOKEN Permissions)" 'INFO' (& $tokenLine $res["$v|build.yml"])
    $fb = & $tokenLine $res["$f|build.yml"]
    Add-Result $T '5' "$f test job token is read-only" $(if ($fb -and $fb -notmatch 'write') { 'PASS' } else { 'INFO' }) $(if ($fb) { $fb } else { 'permissions block not found in the log (CHECK the log format)' })
    $rel = @((Invoke-GhApi -Path "repos/$org/$f/actions/workflows/build.yml/runs?per_page=5").workflow_runs)[0]
    Add-Result $T '5' "$f release job waits for a reviewer" $(if ($rel.status -eq 'waiting' -or $rel.conclusion -eq 'success') { 'PASS' } else { 'INFO' }) "$($rel.status) $($rel.conclusion)"
}

# Step 6 · static checks of the event choice
$vp = Get-File $cfg.VulnerableRepo '.github/workflows/pr-target.yml'; $fp = Get-File $cfg.FixedRepo '.github/workflows/pr-ci.yml'
$fp = ($fp -split "`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"   # the file's comment mentions pull_request_target
Add-Result $T '6' 'fixed CI uses pull_request, not pull_request_target' $(if ($fp -match '(?m)^\s*pull_request:' -and $fp -notmatch 'pull_request_target') { 'PASS' } else { 'FAIL' })
Add-Result $T '6' 'vulnerable exhibit needs allow-unsafe-pr-checkout to run fork code (P28)' 'INFO' $(if ($vp -match 'allow-unsafe-pr-checkout:\s*true') { 'yes' } else { 'no' })
Add-Result $T '6' 'live fork PR test' 'SKIP' 'needs a second GitHub account: see guide G6'

# Step 9 · runners (Bicep is optional)
Add-Result $T '9' 'Azure private networking (bicep/)' 'INFO' 'enable_private_networking=false by default; needs Team/Enterprise Cloud + larger runners'

# Step 10 · tag rewrite
$phases = @(Read-State 'break-it.json')
if (-not $phases) { Add-Result $T '10' 'tag rewrite replay' 'SKIP' 'run ./break-it.ps1' }
foreach ($p in $phases) {
    $when = if ($p.policy_applied) { 'policy on' } else { 'policy off' }
    $u = $p.runs.($cfg.UnlockedRepo); $l = $p.runs.($cfg.LockedRepo)
    if ($u) { Add-Result $T '10' "[$when] $($cfg.UnlockedRepo) (no lockfile)" $(if ($p.policy_applied) { if ($u.conclusion -ne 'success' -and -not $u.marker) { 'PASS' } else { 'FAIL' } } else { 'INFO' }) ("{0}, marker={1} {2}" -f $u.conclusion, $u.marker, $u.reason) }
    if ($l) { Add-Result $T '10' "[$when] $($cfg.LockedRepo) (lockfile): marker never prints" $(if (-not $l.marker) { 'PASS' } else { 'FAIL' }) ("{0}, marker={1}" -f $l.conclusion, $l.marker) }
}

$fails = Show-Results -Table $T -SavePath (Join-Path $sd ("verify-{0:yyyyMMdd-HHmm}.txt" -f (Get-Date)))
exit $fails
