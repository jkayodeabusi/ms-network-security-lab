<#
.SYNOPSIS
    T2·05 · Reads the lab back from GitHub and prints PASS / FAIL per step. Read-only.
.DESCRIPTION
    Run after deploy.ps1 (wait ~3 minutes for the first CI runs). Saves the table to state/verify-<time>.txt and the
    merge-key evidence to state/merge-key.txt. INFO lines are evidence for facts.md, not failures.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
$org = $cfg.Org; $plat = "$org/$($cfg.PlatformRepo)"
$orders = "$org/$($cfg.ServiceRepos[0])"; $payments = "$org/$($cfg.ServiceRepos[1])"
$T = New-ResultTable

function Get-FileText([string] $Repo, [string] $Path, [string] $Ref) {
    $q = if ($Ref) { "?ref=$Ref" } else { '' }
    $b = Invoke-GhApi -Path "repos/$Repo/contents/$Path$q" -AllowNotFound
    if (-not $b) { return $null }
    return [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($b.content -replace '\s', '')))
}

# Step 2 · the reusable workflow and its release tag
$bs = Get-FileText $plat '.github/workflows/build-service.yml'
Add-Result $T '2' 'build-service.yml has on: workflow_call' $(if ($bs -match '(?m)^\s*workflow_call:') { 'PASS' } else { 'FAIL' })
$tag = Invoke-GhApi -Path "repos/$plat/git/ref/tags/$($cfg.ReleaseTag)" -AllowNotFound
Add-Result $T '2' "release tag $($cfg.ReleaseTag) exists" $(if ($tag) { 'PASS' } else { 'FAIL' }) $(if ($tag) { $tag.object.sha.Substring(0, 7) })

# Step 8 · callers pin the tag, and their latest CI run succeeded
$runs = @{}
foreach ($repo in @($orders, $payments)) {
    $ci = Get-FileText $repo '.github/workflows/ci.yml'
    $pinned = $ci -match "build-service\.yml@$([regex]::Escape($cfg.ReleaseTag))\b"
    Add-Result $T '8' "$repo calls build-service@$($cfg.ReleaseTag)" $(if ($pinned) { 'PASS' } else { 'FAIL' })
    $run = Wait-Run -Repo $repo -Workflow 'ci.yml' -TimeoutSeconds $cfg.RunTimeoutSeconds
    $runs[$repo] = $run
    if (-not $run) { Add-Result $T '8' "$repo latest CI run" 'FAIL' 'no run found'; continue }
    Add-Result $T '8' "$repo latest CI run succeeded" $(if ($run.conclusion -eq 'success') { 'PASS' } else { 'FAIL' }) "$($run.conclusion) · $($run.html_url)"
}

# Step 4 · the matrix expanded (payments asks for three Node versions)
$pr = $runs[$payments]
if ($pr) {
    $jobs = @((Invoke-GhApi -Path "repos/$payments/actions/runs/$($pr.id)/jobs?per_page=100").jobs)
    $testJobs = @($jobs | Where-Object { $_.name -match 'test \(' })
    Add-Result $T '4' 'payments matrix expanded to 3 test jobs' $(if ($testJobs.Count -eq 3) { 'PASS' } else { 'FAIL' }) (($testJobs | ForEach-Object name) -join '; ')
    # Step 6 · the composite action ran inside every matrix leg
    $ok = @($testJobs | Where-Object conclusion -eq 'success').Count
    Add-Result $T '6' 'composite setup-and-test succeeded in every leg' $(if ($testJobs.Count -gt 0 -and $ok -eq $testJobs.Count) { 'PASS' } else { 'FAIL' }) "$ok/$($testJobs.Count)"
}

# Steps 5 and 7 · artifact, cache, output hand-off, runner image in the summary/log
$or = $runs[$orders]
if ($or) {
    $arts = @((Invoke-GhApi -Path "repos/$orders/actions/runs/$($or.id)/artifacts").artifacts)
    Add-Result $T '5' 'build artifact uploaded' $(if ($arts.Count -ge 1) { 'PASS' } else { 'FAIL' }) (($arts | ForEach-Object name) -join ', ')
    $caches = Invoke-GhApi -Path "repos/$orders/actions/caches"
    Add-Result $T '5' 'build cache saved' $(if ($caches.total_count -ge 1) { 'PASS' } else { 'FAIL' }) "$($caches.total_count) entr(ies)"
    $log = Get-RunLog -Repo $orders -RunId $or.id
    $out = [regex]::Match($log, 'T205-OUTPUT artifact=([A-Za-z0-9][\w.-]*)')   # real values only, not the echoed script line
    Add-Result $T '5' 'reusable workflow output reached the caller' $(if ($out.Success -and $out.Groups[1].Value -like 'orders-api-*') { 'PASS' } else { 'FAIL' }) $out.Groups[1].Value
    $img = [regex]::Match($log, 'T205-IMAGE label=([\w.-]+) imageos=([\w.-]+) version=([\w.-]+)')   # skips '${RUNNER_LABEL}'
    Add-Result $T '7' 'built on the pinned label (ubuntu-24.04)' $(if ($img.Success -and $img.Groups[1].Value -eq 'ubuntu-24.04' -and $img.Groups[2].Value -eq 'ubuntu24') { 'PASS' } else { 'FAIL' }) $img.Value
    # facts.md A20: does "Set up job" print the runner image? Evidence only.
    $setup = [regex]::Match($log, '(?m)Image:\s*(\S+)')
    Add-Result $T '7' 'Set up job log names the runner image (facts A20)' 'INFO' $(if ($setup.Success) { "yes: $($setup.Value)" } else { 'not found in log text' })
}

# Step 3 · merge-key evidence (facts.md A14)
$mk = Get-LatestRun -Repo $plat -Workflow 'anchors-merge-key-test.yml'
$mkText = if (-not $mk) { 'NO RUN: GitHub did not start the workflow (likely "Invalid workflow file": merge keys not accepted)' }
          elseif ($mk.status -ne 'completed') { "run $($mk.id) still $($mk.status); re-run verify later" }
          elseif ($mk.conclusion -eq 'success') {
              $mlog = Get-RunLog -Repo $plat -RunId $mk.id
              if ($mlog -match 'T205-MERGEKEY shared=from-the-anchor extra=set-locally') { 'MERGE KEYS WORK: both values present' } else { 'run succeeded but the merged value was missing' } }
          else { "run concluded $($mk.conclusion): merge keys not accepted ($($mk.html_url))" }
Add-Result $T '3' 'YAML merge key (<<) on a real runner' 'INFO' $mkText
"$(Get-Date -Format o) · $mkText" | Set-Content -Path (Join-Path $cfg.StateDir 'merge-key.txt') -Encoding UTF8
Add-Result $T '3' 'anchors (&/*) used in build-service.yml' $(if ($bs -match '&build-env' -and $bs -match '\*build-env') { 'PASS' } else { 'FAIL' })

# Step 9 · org workflow template
$tpl = Get-FileText "$org/$($cfg.DotGithubRepo)" 'workflow-templates/service-ci.yml'
$prop = Get-FileText "$org/$($cfg.DotGithubRepo)" 'workflow-templates/service-ci.properties.json'
Add-Result $T '9' 'org template + properties in .github repo' $(if ($tpl -and $prop) { 'PASS' } else { 'FAIL' })

# Step 1 · the drift report finds the pasted copy and its retired label
$drift = foreach ($r in $cfg.DriftRepos) { Get-FileText "$org/$r" '.github/workflows/ci.yml' }
$found = @($cfg.RetiredLabels | Where-Object { ($drift -join "`n") -match "runs-on:\s*$([regex]::Escape($_))\b" })
Add-Result $T '1' 'drifted copy present for the report (retired label)' $(if ($found) { 'PASS' } else { 'FAIL' }) ($found -join ', ')

# Step 10 · re-runs: shown on camera with `gh run rerun <id> --failed`; nothing to assert on a green run
Add-Result $T '10' 're-run failed jobs' 'INFO' 'gh run rerun <run-id> --failed -R <repo>  (or POST /actions/runs/{id}/rerun-failed-jobs)'

# Step 11 · Azure Pipelines files ship in the repo; not deployed (no Azure DevOps org needed)
$ap = Join-Path (Split-Path -Parent $PSScriptRoot) 'azure-pipelines'
Add-Result $T '11' 'Azure Pipelines template + caller present' $(if ((Test-Path "$ap\templates\build-service.yml") -and (Test-Path "$ap\azure-pipelines.yml")) { 'PASS' } else { 'FAIL' }) 'not deployed; parsed by the repo lint'

$fails = Show-Results $T -SavePath (Join-Path $cfg.StateDir ("verify-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss')))
exit $fails
