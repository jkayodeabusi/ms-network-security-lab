<#
.SYNOPSIS
    T2·06 · Step 10 · replays a tag rewrite on the demo action WE OWN, then runs both callers. -Restore puts v1 back.
.DESCRIPTION
    1. Moves setup-tool's v1 tag to a new commit (a child of the original) that prints TAG-REWRITTEN-MARKER.
       Harmless: no secret is read, no real third-party action is touched (facts H1-H4 describe the real attack).
    2. Starts tool.yml in quillstack-legacy (no lockfile) and quillstack-sdk (lockfile), waits, and records whether the
       marker appeared. Run it twice:
         before apply-org-policy.ps1 → legacy prints the marker; sdk runs the LOCKED commit (no marker)
         after  apply-org-policy.ps1 → legacy FAILS on SHA pinning / Require lockfile; sdk still green, no marker
    Each run appends a phase to state/break-it.json, which verify.ps1 reads.
    Needs: gh with scopes repo, workflow; git (gh auth setup-git).
.EXAMPLE
    ./break-it.ps1 -WhatIf
    ./break-it.ps1
    ./break-it.ps1 -Restore
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Restore, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $action = "$org/$($cfg.ActionRepo)"; $tag = $cfg.ReleaseTag
$deployFile = Join-Path $cfg.StateDir 'deploy.json'
if (-not (Test-Path $deployFile)) { throw "No $deployFile. Run deploy.ps1 first." }
$deploy = Get-Content $deployFile -Raw | ConvertFrom-Json
$original = $deploy.action_v1_sha
$current = (Invoke-GhApi -Path "repos/$action/git/ref/tags/$tag").object.sha

if ($Restore) {
    Write-Step '10' "Restore: $action $tag → $($original.Substring(0,7))"
    if ($current -eq $original) { Write-Ok "$tag already points at the original commit" }
    elseif ($PSCmdlet.ShouldProcess($action, "move tag $tag back to $original")) {
        $null = Invoke-GhApi -Method PATCH -Path "repos/$action/git/refs/tags/$tag" -Body @{ sha = $original; force = $true }
        Write-Ok "$tag → $($original.Substring(0,7))"
    }
    if ((Invoke-GhApi -Path "repos/$action/git/ref/heads/rewrite" -AllowNotFound) -and $PSCmdlet.ShouldProcess($action, 'delete branch rewrite')) {
        $null = Invoke-GhApi -Method DELETE -Path "repos/$action/git/refs/heads/rewrite"; Write-Ok 'branch rewrite deleted'
    }
    return
}

Write-Step '10' "Tag rewrite: move $action@$tag to a commit that prints the marker"
if ($current -ne $original) { Write-Ok "$tag already rewritten (→ $($current.Substring(0,7))); reusing it" }
elseif ($PSCmdlet.ShouldProcess($action, "move tag $tag to a new commit")) {
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("lab-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        Invoke-Native { & git clone --quiet "https://github.com/$action.git" $tmp } | Out-Null
        Push-Location $tmp
        try {
            Invoke-Native { & git checkout --quiet -b rewrite $original } | Out-Null
            $f = Join-Path $tmp 'action.yml'
            # No ': ' inside the marker: in a plain YAML value it breaks the action file (seen live 2026-12-16)
            $t = [IO.File]::ReadAllText($f).Replace('run: echo "setup-tool v1 OK"', 'run: echo "TAG-REWRITTEN-MARKER (harmless T2-06 lab marker, the v1 tag was moved)"')
            [IO.File]::WriteAllText($f, $t)
            Invoke-Native { & git -c user.name='ms-security-lab' -c user.email='lab@users.noreply.github.com' commit --quiet -am 'T2·06 break-it: rewritten v1 (harmless marker)' } | Out-Null
            Invoke-Native { & git push --quiet origin rewrite } | Out-Null
            Invoke-Native { & git tag -f $tag; & git push --quiet --force origin "refs/tags/$tag" } | Out-Null
            if ($LASTEXITCODE -ne 0) { throw 'pushing the moved tag failed' }
            $current = (& git rev-parse HEAD).Trim()
        } finally { Pop-Location }
    } finally { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
    Write-Ok "${tag}: $($original.Substring(0,7)) → $($current.Substring(0,7))"
}
if ($WhatIfPreference) { return }

$policyOn = Test-Path (Join-Path $cfg.StateDir 'org-policy.json')
$since = (Get-Date).AddSeconds(-30)
$phase = [ordered]@{ at = (Get-Date).ToString('o'); policy_applied = $policyOn; tag_sha = $current; runs = [ordered]@{} }
foreach ($r in @($cfg.UnlockedRepo, $cfg.LockedRepo)) {
    $null = Invoke-GhApi -Method POST -Path "repos/$org/$r/actions/workflows/tool.yml/dispatches" -Body @{ ref = 'main' }
}
foreach ($r in @($cfg.UnlockedRepo, $cfg.LockedRepo)) {
    $run = Wait-Run -Repo "$org/$r" -Workflow 'tool.yml' -Since $since -TimeoutSeconds $cfg.RunTimeoutSeconds
    if (-not $run) { Write-Warning "${r}: no run found"; continue }
    $log = Get-RunLog -Repo "$org/$r" -RunId $run.id
    $marker = $log -match 'TAG-REWRITTEN-MARKER \(harmless'
    $phase.runs[$r] = [ordered]@{ conclusion = $run.conclusion; marker = $marker; url = $run.html_url
                                  reason = ([regex]::Match($log, '(?im)^.*(pinned to a full-length commit SHA|lockfile).*$')).Value.Trim() }
    Write-Host ("  {0,-20} {1,-9} marker={2}  {3}" -f $r, $run.conclusion, $marker, $run.html_url)
}
$file = Join-Path $cfg.StateDir 'break-it.json'
$all = @(); if (Test-Path $file) { $o = Get-Content $file -Raw | ConvertFrom-Json; foreach ($i in $o) { $all += $i } }   # unroll: PS 5.1 returns a JSON array as one object
$all += [pscustomobject]$phase
ConvertTo-Json -InputObject @($all) -Depth 6 | Set-Content $file -Encoding UTF8
Write-Ok "phase recorded in $file (policy applied: $policyOn)"
