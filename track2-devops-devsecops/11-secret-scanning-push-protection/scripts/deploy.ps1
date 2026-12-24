<#
.SYNOPSIS
    T2·11 Steps 1 and 2 · a private repo with a key in its history, then the day it becomes public.
.DESCRIPTION
    Free: one public repo in a Free org. The "key" is GitHub's own sample token. It opens nothing.
    Step 1: private repo. One commit adds a key, the next one deletes it.
    Step 2: the repo becomes PUBLIC. Secret scanning and push protection go on, and the scan reads the whole history.
    Needs: gh with scope repo, git, Node.js 24. You must be an owner of the TEST org.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.Repo)"; $key = Get-TestKey History

Write-Step '1' "$($cfg.Repo), private: a key goes in, and the next commit takes it out"
$there = Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic
if ($there) { Write-Note 'the repo exists already, so its history is left alone' }
else {
    $null = Publish-LabRepo -Org $cfg.Org -Name $cfg.Repo -SourceDir (Join-Path (Split-Path -Parent $PSScriptRoot) "repos\$($cfg.Repo)") -Topic $cfg.Topic -Visibility private
    if ($PSCmdlet.ShouldProcess($repo, 'push two commits: add the key, delete the key')) {
        Invoke-InClone $repo {
            $null = New-Item -ItemType Directory -Force config
            Write-File 'config\payout.json' "{`n  `"partnerKey`": `"$key`"`n}`n"; Invoke-Commit 'Quick fix: payouts were failing'
            Remove-Item 'config\payout.json'; Invoke-Commit 'Remove key from config'
            Invoke-Native { & git push --quiet origin HEAD:main } | Out-Null
            if ($LASTEXITCODE -ne 0) { throw 'git push failed' }
        }
        $null = Invoke-Desk $cfg accept $key
        Write-Ok "the file is gone from main. The partner still answers this key: $(Invoke-Desk $cfg check $key)"
    }
}

Write-Step '2' 'The repo becomes public, with secret scanning and push protection on'
if (-not $PSCmdlet.ShouldProcess($repo, 'make PUBLIC, turn on secret scanning and push protection')) { return }
$t0 = Get-Date
$null = Invoke-GhApi -Method PATCH -Path "repos/$repo" -Body @{ visibility = 'public' }
$null = Invoke-GhApi -Method PATCH -Path "repos/$repo" -Body @{ security_and_analysis = @{ secret_scanning = @{ status = 'enabled' }; secret_scanning_push_protection = @{ status = 'enabled' } } }
Write-Ok 'public, scanning on, push protection on'
if (Read-State $cfg 'history.json') { Write-Note 'the history alert was recorded earlier'; return }
Write-Note 'waiting for the scan of the history'
$a = Wait-NewAlert $cfg $repo
$l = @(Invoke-GhApi -Path "repos/$repo/secret-scanning/alerts/$($a.number)/locations" | ForEach-Object { $_ })[0].details
Save-State $cfg 'history.json' ([ordered]@{ ran = (Get-Date).ToString('o'); alert = $a.number; type = $a.secret_type; state = $a.state; validity = $a.validity; path = $l.path; line = $l.start_line
                                            onMainToday = [bool](Invoke-GhApi -Path "repos/$repo/contents/config/payout.json" -AllowNotFound); minutes = [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) })
Write-Ok "alert $($a.number): $($a.secret_type) in $($l.path), line $($l.start_line), in a file that isn't on main any more"
Write-Host "`nNext: ./rotate.ps1 -Alert $($a.number) -For History"
