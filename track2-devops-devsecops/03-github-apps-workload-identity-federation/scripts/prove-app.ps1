<#
.SYNOPSIS
    T2·03 Step 6 · runs the trusted workflow and its untrusted copy, and records what each one could do.
.DESCRIPTION
    Expected: the trusted run reaches 1 repo, reads the ledger, can't see the notes repo and can't write.
    The copy gets no token at all. Needs: gh with scopes repo, workflow; guide G4 and G5 done; deploy.ps1 run twice.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.BotRepo)"
if (-not (Get-LabRepo -Org $cfg.Org -Name $cfg.BotRepo -Topic $cfg.Topic)) { throw "$repo not found. Run deploy.ps1." }
if (-not (Invoke-GhApi -Path "repos/$repo/actions/variables/APP_CLIENT_ID" -AllowNotFound)) { throw 'APP_CLIENT_ID is not set. Do guide G4, then deploy.ps1 again.' }

$out = [ordered]@{ ran = (Get-Date).ToString('o') }
foreach ($w in 'release-notes.yml', 'untrusted-copy.yml') {
    if (-not $PSCmdlet.ShouldProcess("$repo $w", 'run workflow')) { continue }
    Write-Step '6' $w
    $since = (Get-Date).AddSeconds(-5)
    $null = Invoke-GhApi -Method POST -Path "repos/$repo/actions/workflows/$w/dispatches" -Body @{ ref = 'main' }
    $run = Wait-Run -Repo $repo -Workflow $w -Since $since -TimeoutSeconds 300
    if (-not $run) { throw "$w did not start" }
    # Printed output only: the log also repeats the script's own text, in colour codes, right after the timestamp
    $marks = @([regex]::Matches((Get-RunLog -Repo $repo -RunId $run.id), '(?m)Z (T203-[A-Z0-9=-]+)\s*$') | ForEach-Object { $_.Groups[1].Value })
    $marks | ForEach-Object { Write-Ok $_ }
    $out[$w] = [ordered]@{ conclusion = $run.conclusion; marks = $marks }
}
if (-not $WhatIfPreference) { $out | ConvertTo-Json -Depth 5 | Set-Content -Path (Join-Path $cfg.StateDir 'prove-app.json') -Encoding UTF8 }
