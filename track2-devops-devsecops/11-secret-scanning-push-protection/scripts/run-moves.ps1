<#
.SYNOPSIS
    T2·11 Steps 4 and 5 · a push with a key is refused, then fixed. A push with our own key format isn't refused, and the pull request catches it.
.EXAMPLE
    ./run-moves.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.Repo)"
if (-not (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic)) { throw 'Run deploy.ps1 first.' }
if (-not $PSCmdlet.ShouldProcess($repo, 'push a sample key (refused), push the fix, open one pull request')) { return }
$stamp = (Get-Date).ToString('MMddHHmm')

Write-Step '4' 'git push, with a key in the commit'
Invoke-InClone $repo {
    Invoke-Native { & git switch --quiet -c "refund-$stamp" } | Out-Null
    Write-File 'src\refund.js' "export const key = '$(Get-TestKey Blocked)';`n"; Invoke-Commit 'Add refunds'
    $out = Invoke-Native { & git push origin HEAD } | Out-String; $refused = $LASTEXITCODE -ne 0
    $shown = Hide-Private $out $cfg; $shown -split "`n" | ForEach-Object { Write-Host "  $($_.TrimEnd())" }
    Write-File 'src\refund.js' "export const key = () => process.env.PAYOUT_KEY;`n"; Invoke-Commit 'Add refunds' -Amend
    Invoke-Native { & git push --quiet origin HEAD } | Out-Null; $fixed = $LASTEXITCODE -eq 0
    Save-State $cfg 'push.json' ([ordered]@{ ran = (Get-Date).ToString('o'); refused = $refused; ruleNamed = $out -match 'GH013|PUSH PROTECTION|push protection'; message = $shown; pushedAfterAmend = $fixed })
    if (-not $refused) { throw 'The push went through. Is push protection on?' }
    if (-not $fixed) { throw 'The fixed commit was refused too.' }
    Write-Ok 'refused with the key in it, accepted once the commit itself was fixed'
}

Write-Step '5' 'Our own key format: GitHub lets it in, our check does not'
$t0 = (Get-Date).AddSeconds(-5); $branch = "price-list-$stamp"; $script:pushed = $false
Invoke-InClone $repo {
    Invoke-Native { & git switch --quiet -c $branch } | Out-Null
    Write-File 'src\prices.js' "export const live = '$(Get-HouseKey)';`n"; Invoke-Commit 'Price list'
    Invoke-Native { & git push --quiet origin HEAD } | Out-Null; $script:pushed = $LASTEXITCODE -eq 0
}
if (-not $script:pushed) { throw 'GitHub refused our made-up format. That is news: read the message with a manual push.' }
$pr = Invoke-GhApi -Method POST -Path "repos/$repo/pulls" -Body @{ title = 'Price list'; head = $branch; base = 'main'; body = 'T2·11 step 5. Do not merge.' }
$run = Wait-Run -Repo $repo -Workflow 'house-keys.yml' -Since $t0 -TimeoutSeconds 300
if (-not $run) { throw 'house-keys.yml did not run' }
$log = Get-RunLog -Repo $repo -RunId $run.id; $found = $log -match 'T211-HOUSE-KEY-FOUND'
$null = Invoke-GhApi -Method PATCH -Path "repos/$repo/pulls/$($pr.number)" -Body @{ state = 'closed' }
Save-State $cfg 'house-key.json' ([ordered]@{ ran = (Get-Date).ToString('o'); githubLetItIn = $true; checkConclusion = $run.conclusion; found = $found; fullKeyInLog = $log.Contains((Get-HouseKey)); pull = $pr.number })
if (-not $found -or $run.conclusion -ne 'failure') { throw "Expected the check to fail. It said: $($run.conclusion)" }
Write-Ok 'T211-HOUSE-KEY-FOUND: caught, but only after the push. The paid custom pattern stops it before.'
