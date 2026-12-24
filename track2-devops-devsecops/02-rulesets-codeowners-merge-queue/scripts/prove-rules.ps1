<#
.SYNOPSIS
    T2·02 Step 7 · tries to break each rule and records what GitHub answers.
.DESCRIPTION
    1 direct push to main   2 force-push to main   3 delete main   4 move a release tag   5 merge a PR that removes the fix
    Every try should be refused. The last PR stays open for screenshots; teardown removes it. Writes state/proofs.json.
    Needs: gh with scopes repo, workflow; run apply-rulesets.ps1 first.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.Repo)"
if (-not (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic)) { throw "$repo not found." }
# Safety: these tries are only harmless when main is really protected
$active = @(Invoke-GhApi -Path "repos/$repo/rules/branches/main" | ForEach-Object { $_ } | ForEach-Object { $_.type })
if ($active -notcontains 'non_fast_forward') { throw 'main is not protected yet. Run apply-rulesets.ps1 first.' }
if (-not $PSCmdlet.ShouldProcess($repo, 'try to break every rule')) { return }

$git = @('-c', 'user.name=ms-security-lab', '-c', 'user.email=lab@users.noreply.github.com')
$proofs = @()
function Test-Refused([string] $Name, [scriptblock] $Try) {
    $out = (Invoke-Native $Try | Out-String); $refused = $LASTEXITCODE -ne 0
    $why = @($out -split "`n" | Where-Object { $_ -match '^remote: - |GH0\d\d|refus|not mergeable|prohibit|policy|must be made|Waiting on|is failing' -and $_ -notmatch '^\{' } | ForEach-Object { ($_ -replace '^remote:\s*', '').Trim() } | Select-Object -First 5) -join ' | '
    if ($refused) { Write-Ok "$Name refused: $why" } else { Write-Warning "$Name was ALLOWED" }
    $script:proofs += [pscustomobject]@{ try = $Name; refused = $refused; answer = $why.Replace($cfg.Org, '<test-org>') }
}
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('lab-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
try {
    Invoke-Native { & git clone --quiet "https://github.com/$repo.git" $tmp } | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'git clone failed. Run: gh auth setup-git' }
    Push-Location $tmp
    try {
        Write-Step '7' 'Trying to break the rules'
        Add-Content README.md 'direct edit'
        Invoke-Native { & git @git commit --quiet -am 'direct to main' } | Out-Null
        Test-Refused 'direct push to main' { & git push origin HEAD:main }
        Invoke-Native { & git reset --quiet --hard origin/main~1 } | Out-Null
        Test-Refused 'force-push to main' { & git push --force origin HEAD:main }
        Test-Refused 'delete main' { & git push origin --delete main }
        Invoke-Native { & git fetch --quiet --tags } | Out-Null
        if (-not (& git tag -l 'v1.0.0')) { Invoke-Native { & git tag v1.0.0 origin/main; & git push --quiet origin refs/tags/v1.0.0 } | Out-Null }
        Invoke-Native { & git tag -f v1.0.0 HEAD } | Out-Null
        Test-Refused 'move release tag v1.0.0' { & git push --force origin refs/tags/v1.0.0 }

        # A pull request that quietly removes the security fix
        $b = 'refactor-payout-{0:MMddHHmm}' -f (Get-Date)
        Invoke-Native { & git switch --quiet -c $b origin/main; & git checkout --quiet origin/main~1 -- src/payout.js; & git @git commit --quiet -m 'Refactor payout check'; & git push --quiet origin $b } | Out-Null
        $made = Invoke-Native { & gh pr create -R $repo --base main --head $b --title 'Refactor payout check' --body 'Lab PR: it removes the negative-payout fix.' } | Out-String
        if ($made -notmatch '/pull/(\d+)') { throw "gh pr create failed: $made" }   # gh can print hints after the link
        $pr = [int]$Matches[1]
        $run = Wait-Run -Repo $repo -Workflow 'ci.yml' -Since (Get-Date).ToUniversalTime().AddMinutes(-3) -TimeoutSeconds 240
        Write-Note "PR $pr · ci: $($run.conclusion)"
        Test-Refused 'merge the PR that removes the fix' { & gh api -X PUT "repos/$repo/pulls/$pr/merge" -f merge_method=squash }   # not 'gh pr merge': that fails on the auto-merge setting, not on our rules
        $v = (Invoke-Native { & gh pr view $pr -R $repo --json 'mergeStateStatus,reviewDecision' 2>$null } | Out-String | ConvertFrom-Json)
    } finally { Pop-Location }
} finally { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
[ordered]@{ ran = (Get-Date).ToString('o'); proofs = $proofs; pr = $pr; ci = $run.conclusion; mergeState = $v.mergeStateStatus; review = $v.reviewDecision } |
    ConvertTo-Json -Depth 5 | Set-Content -Path (Join-Path $cfg.StateDir 'proofs.json') -Encoding UTF8
