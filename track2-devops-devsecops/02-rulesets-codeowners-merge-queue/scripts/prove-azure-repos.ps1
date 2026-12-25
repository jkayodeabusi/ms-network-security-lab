<#
.SYNOPSIS
    T2·02 Step 10 · proves the branch policies in Azure Repos: the same push, before and after, and a pull request that breaks a test.
.DESCRIPTION
    Makes its own repo and pipeline (free) in your TEST project, so your other repos aren't touched.
    Before : no policies. A force-push erases the security fix. Then main is put back.
    After  : azure-repos-policies.ps1 sets the policies. The same push, a normal push and the pull request must all be refused.
    It ends by listing who holds a permission that walks around the policies (guide G10, item 3). Reads only.
    Needs: Azure CLI with the azure-devops extension, signed in; git; one free hosted pipeline job.
.EXAMPLE
    ./prove-azure-repos.ps1 -Organization https://dev.azure.com/<org> -Project <project>
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [string] $Organization, [Parameter(Mandatory)] [string] $Project, [string] $Repository = 'payments-legacy')

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$root = Split-Path -Parent $PSScriptRoot; $Organization = $Organization.TrimEnd('/')
$scope = @('--organization', $Organization, '--project', $Project); $orgOnly = @('--organization', $Organization)
$ado = '499b84ac-1321-427f-aa17-267ca6975798'   # Azure DevOps itself, the same ID in every tenant
$stateDir = Join-Path $root 'state'; $null = New-Item -ItemType Directory -Force $stateDir -WhatIf:$false
function Invoke-AzJson([string[]] $A) {
    $o = Invoke-Native { & az @A --only-show-errors -o json } | Out-String
    if ($LASTEXITCODE -ne 0) { throw "az $($A[0..2] -join ' ') failed: $o" }
    if ($o.Trim()) { return ($o | ConvertFrom-Json) }
}
if (-not $PSCmdlet.ShouldProcess("$Project/$Repository", 'create the lab repo and pipeline, force-push to its main, set policies, open a pull request')) { return }

# The sign-in for git goes through the environment: never in a file, never on a command line
$t = (Invoke-AzJson @('account', 'get-access-token', '--resource', $ado)).accessToken
$env:GIT_CONFIG_COUNT = '1'; $env:GIT_CONFIG_KEY_0 = 'http.extraheader'; $env:GIT_CONFIG_VALUE_0 = "Authorization: Bearer $t"; $env:GIT_TERMINAL_PROMPT = '0'
$me = @('-c', 'user.name=ms-security-lab', '-c', 'user.email=lab@users.noreply.github.com', '-c', 'core.autocrlf=false')
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('lab-' + [guid]::NewGuid().ToString('N').Substring(0, 8)); $R = [ordered]@{ ran = (Get-Date).ToString('o') }
function Push-It([string[]] $A) {
    $o = Invoke-Native { & git push @A } | Out-String; $ok = $LASTEXITCODE -eq 0
    ($o -split "`n" | Where-Object { $_ -match 'TF\d{5,}|rejected|forced update' }) | ForEach-Object { Write-Host "  $($_.Trim())" }
    return $ok
}
function Test-Fix { $null = Invoke-Native { & git fetch --quiet origin main }; return ((Invoke-Native { & git show origin/main:src/payout.js } | Out-String) -match 'SECURITY FIX') }
try {
    Write-Step '10a' "The old repo $Repository, with the security fix on main"
    $repo = @(Invoke-AzJson (@('repos', 'list') + $scope)) | ForEach-Object { $_ } | Where-Object name -eq $Repository
    if (-not $repo) { $repo = Invoke-AzJson (@('repos', 'create', '--name', $Repository) + $scope); Write-Ok 'created' }
    Invoke-Native { & git clone --quiet $repo.remoteUrl $tmp } | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'git clone failed' }
    Push-Location $tmp
    if (-not (Invoke-Native { & git ls-remote --heads origin main } | Out-String).Trim()) {
        Invoke-Native { & git checkout --quiet -B main } | Out-Null
        Copy-Item (Join-Path $root 'repos\payments-legacy\*') . -Recurse; foreach ($d in 'src', 'test', 'package.json') { Copy-Item (Join-Path $root "repos\payments\$d") . -Recurse }
        Copy-Item (Join-Path $root 'repos\_before-fix\src\payout.js') src\payout.js -Force
        Invoke-Native { & git add -A; & git @me commit --quiet -m 'Payments, before the fix' } | Out-Null
        Copy-Item (Join-Path $root 'repos\payments\src\payout.js') src\payout.js -Force
        Invoke-Native { & git @me commit --quiet -am 'SECURITY FIX: refuse negative payouts' } | Out-Null
        if (-not (Push-It @('--quiet', '-u', 'origin', 'main'))) { throw 'the first push failed' }
    } elseif ((Get-Content README.md -Raw) -notmatch 'ms-security-lab-t202') { throw "$Repository exists and isn't this lab's repo. Nothing was changed." }
    $good = "$(Invoke-Native { & git rev-parse origin/main })".Trim(); $fix = "$(Invoke-Native { & git log --format=%H '--grep=SECURITY FIX' -1 origin/main })".Trim()
    $pipe = @(Invoke-AzJson (@('pipelines', 'list', '--name', "$Repository-test") + $scope)) | ForEach-Object { $_ } | Select-Object -First 1
    if (-not $pipe) { $pipe = Invoke-AzJson (@('pipelines', 'create', '--name', "$Repository-test", '--repository', $Repository, '--repository-type', 'tfsgit', '--branch', 'main', '--yml-path', 'azure-pipelines.yml', '--skip-first-run', 'true') + $scope); Write-Ok "pipeline $Repository-test" }

    # An old laptop: it never pulled the fix, it adds one harmless commit, and it forces the push
    Invoke-Native { & git checkout --quiet -B old-laptop "$fix~1" } | Out-Null; Add-Content README.md 'Release notes for Friday'
    Invoke-Native { & git @me commit --quiet -am 'Release notes' } | Out-Null
    $policies = @(Invoke-AzJson (@('repos', 'policy', 'list', '--repository-id', $repo.id, '--branch', 'main') + $scope) | ForEach-Object { $_ })
    if (-not $policies) {
        Write-Step '10b' 'Before: git push --force, no policies'
        $p = Push-It @('--force', 'origin', 'HEAD:main'); $f = Test-Fix; $R.before = @{ pushed = $p; fixOnMain = $f }
        Write-Host "  pushed: $p · security fix on main: $f" -ForegroundColor $(if ($f) { 'Green' } else { 'Red' })
        if ($p) { Invoke-Native { & git push --quiet --force origin "${good}:refs/heads/main" } | Out-Null; if (-not (Test-Fix)) { throw 'main was not put back' }; Write-Ok 'main is back on the fixed commit' }
    } else { Write-Note 'policies are already on: the "before" push is skipped' }

    Write-Step '10c' 'The policies'
    & (Join-Path $PSScriptRoot 'azure-repos-policies.ps1') -Organization $Organization -Project $Project -Repository $Repository -BuildDefinitionId $pipe.id -Confirm:$false

    Write-Step '10d' 'After: the same force-push'
    $p = Push-It @('--force', 'origin', 'HEAD:main'); $f = Test-Fix; $R.force = @{ pushed = $p; fixOnMain = $f }
    Write-Host "  pushed: $p · security fix on main: $f" -ForegroundColor $(if ($f) { 'Green' } else { 'Red' })
    Write-Step '10e' 'A normal push, straight to main'
    Invoke-Native { & git checkout --quiet -B direct origin/main } | Out-Null; Add-Content README.md 'A small direct change'; Invoke-Native { & git @me commit --quiet -am 'Direct change' } | Out-Null
    $p = Push-It @('origin', 'HEAD:main'); $R.direct = @{ pushed = $p }; Write-Host "  pushed: $p" -ForegroundColor $(if ($p) { 'Red' } else { 'Green' })

    Write-Step '10f' 'A pull request that takes the fix out, approved by its own author'
    $b = 'simplify-payout-' + (Get-Date -Format 'HHmmss'); Invoke-Native { & git checkout --quiet -B $b origin/main } | Out-Null
    Copy-Item (Join-Path $root 'repos\_before-fix\src\payout.js') src\payout.js -Force; Invoke-Native { & git @me commit --quiet -am 'Simplify the payout check' } | Out-Null
    if (-not (Push-It @('--quiet', 'origin', $b))) { throw 'could not push the branch' }
    $pr = Invoke-AzJson (@('repos', 'pr', 'create', '--repository', $Repository, '--source-branch', $b, '--target-branch', 'main', '--title', 'Simplify the payout check') + $scope)
    $null = Invoke-AzJson (@('repos', 'pr', 'set-vote', '--id', "$($pr.pullRequestId)", '--vote', 'approve') + $orgOnly)
    $end = (Get-Date).AddMinutes(6)
    do { Start-Sleep -Seconds 8; $pol = @(Invoke-AzJson (@('repos', 'pr', 'policy', 'list', '--id', "$($pr.pullRequestId)") + $orgOnly) | ForEach-Object { $_ }); $build = $pol | Where-Object { $_.configuration.type.displayName -eq 'Build' } } while ($build.status -in 'queued', 'running' -and (Get-Date) -lt $end)
    $R.policies = [ordered]@{}; foreach ($x in $pol) { $R.policies[$x.configuration.type.displayName] = $x.status; Write-Note "$($x.configuration.type.displayName): $($x.status)" }
    $out = Invoke-Native { & az repos pr update --id "$($pr.pullRequestId)" --status completed --squash true @orgOnly --only-show-errors -o none } | Out-String
    if ($out.Trim()) { Write-Host "  $(($out.Trim() -split "`n")[0].Trim())" }
    Start-Sleep -Seconds 5; $now = Invoke-AzJson (@('repos', 'pr', 'show', '--id', "$($pr.pullRequestId)") + $orgOnly); $R.pullRequest = $now.status
    Write-Host "  pull request after 'complete': $($now.status)" -ForegroundColor $(if ($now.status -eq 'completed') { 'Red' } else { 'Green' })

    Write-Step '10g' 'Who can walk around the policies?'
    $ns = '2e9eb7ed-3c0a-47d4-87c1-0ffdd275fd87'; $bits = [ordered]@{ 'Force push' = 8; 'Bypass policies when pushing' = 128; 'Bypass policies when completing pull requests' = 32768 }   # the Git Repositories namespace
    $tok = "repoV2/$($repo.project.id)"; $found = @()
    $acls = foreach ($q in @('repoV2', 'false'), @($tok, 'true')) { (Invoke-AzJson @('rest', '--resource', $ado, '--url', "$Organization/_apis/accesscontrollists/$ns", '--url-parameters', "token=$($q[0])", "recurse=$($q[1])", 'api-version=7.1')).value }
    foreach ($acl in $acls) {
        if ($acl.token -ne 'repoV2' -and $acl.token -ne $tok -and $acl.token -notlike "$tok/$($repo.id)*") { continue }
        foreach ($a in $acl.acesDictionary.PSObject.Properties.Value) { foreach ($k in $bits.Keys) { if ($a.allow -band $bits[$k]) {
            $who = (Invoke-AzJson @('rest', '--resource', $ado, '--url', "$($Organization -replace '//dev\.', '//vssps.dev.')/_apis/identities", '--url-parameters', "descriptors=$($a.descriptor)", 'api-version=7.1')).value[0]
            $where = if ($acl.token -eq 'repoV2') { 'every repo in the organization' } elseif ($acl.token -eq $tok) { 'every repo in the project' } elseif ($acl.token -like '*/refs/*') { 'one branch' } else { 'this repo' }
            $found += [pscustomobject]@{ permission = $k; where = $where; who = $(if ($who.isContainer) { $who.providerDisplayName -replace '^\[.*\]\\', '' } else { '<a person>' }) } } } }
    }
    $R.bypass = $found; foreach ($x in $found) { Write-Note "$($x.permission): $($x.who) ($($x.where))" }
    if (-not ($found | Where-Object permission -like 'Bypass*')) { Write-Ok 'nobody has a bypass permission set to Allow (organization, project, repo, branches)' } else { Write-Warning 'somebody can bypass the policies' }
} finally {
    if ((Get-Location).Path -like "*$(Split-Path $tmp -Leaf)*") { Pop-Location }
    'GIT_CONFIG_COUNT', 'GIT_CONFIG_KEY_0', 'GIT_CONFIG_VALUE_0', 'GIT_TERMINAL_PROMPT' | ForEach-Object { Remove-Item "Env:$_" -ErrorAction SilentlyContinue }
    # git can hold the folder for a moment. A leftover temp folder isn't worth failing for
    for ($i = 1; (Test-Path $tmp) -and $i -le 5; $i++) { Start-Sleep -Seconds 1; Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path $tmp) { Write-Note "left behind: $tmp" }
}
$R | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $stateDir 'azure-repos.json') -Encoding UTF8
$bad = @(); if ($R.force.pushed -or -not $R.force.fixOnMain) { $bad += 'force-push' }; if ($R.direct.pushed) { $bad += 'direct push' }; if ($R.pullRequest -ne 'active') { $bad += 'pull request' }; if ($R.policies['Build'] -ne 'rejected') { $bad += 'build validation' }
if ($bad) { throw "Not refused as expected: $($bad -join ', ')" }
Write-Host ''; Write-Ok 'refused: the force-push, the direct push and the pull request'
