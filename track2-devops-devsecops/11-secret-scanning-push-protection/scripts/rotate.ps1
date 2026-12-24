<#
.SYNOPSIS
    T2·11 Step 3 · changes the key first, proves the old one is dead, and only then closes the alert.
.DESCRIPTION
    tools/desk.mjs plays the partner that issues keys. The new key goes straight into the repo's Actions secret PAYOUT_KEY.
    It's never printed or saved here.
.EXAMPLE
    ./rotate.ps1 -Alert 1 -For History
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [int] $Alert, [Parameter(Mandatory)] [ValidateSet('History', 'Bypass')] [string] $For, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.Repo)"; $old = Get-TestKey $For
if (-not (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic)) { throw 'Run deploy.ps1 first.' }

Write-Step '3' "Alert ${Alert}: rotate, prove, close"
if (-not $PSCmdlet.ShouldProcess("$repo, alert $Alert", 'make a new key, refuse the old one, close the alert as revoked')) { return }
$before = Invoke-Desk $cfg check $old
$new = Invoke-Desk $cfg new
$null = Invoke-Native { $new | & gh secret set PAYOUT_KEY -R $repo }; if ($LASTEXITCODE -ne 0) { throw 'gh secret set PAYOUT_KEY failed. The old key was not touched.' }
if ((Invoke-Desk $cfg check $new) -ne '200') { throw 'The new key does not work. The old one was not touched.' }
$null = Invoke-Desk $cfg refuse $old
$after = Invoke-Desk $cfg check $old
Write-Ok "old key before: $before · old key now: $after · new key: 200, and only in the Actions secret"
if ($after -ne '401') { throw 'The old key still works. The alert stays open.' }
$a = Invoke-GhApi -Method PATCH -Path "repos/$repo/secret-scanning/alerts/$Alert" -Body @{ state = 'resolved'; resolution = 'revoked'; resolution_comment = 'Key changed at the partner. Old key tested: 401.' }
Save-State $cfg "rotate-$For.json" ([ordered]@{ ran = (Get-Date).ToString('o'); alert = $Alert; oldBefore = $before; oldAfter = $after; newKey = '200'; state = $a.state; resolution = $a.resolution })
Write-Ok "alert ${Alert}: $($a.state), $($a.resolution). The string is still in the history, and it opens nothing."
