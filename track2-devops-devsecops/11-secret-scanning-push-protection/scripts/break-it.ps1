<#
.SYNOPSIS
    T2·11 Step 6 · one click on "It's used in tests" (Open), then the look that finds it (Restore).
.DESCRIPTION
    Open   : the push is refused. The person who pushed gives the reason used_in_tests, and pushes again. The alert is born closed.
    Restore: lists every key that was waved through, reopens the alert, and hands over to rotate.ps1.
    The key is GitHub's sample token. It opens nothing.
.EXAMPLE
    ./break-it.ps1 -Phase Open
    ./break-it.ps1 -Phase Restore
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Open', 'Restore')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.Repo)"; $key = Get-TestKey Bypass
if (-not (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic)) { throw 'Run deploy.ps1 first.' }

Write-Step '6' "Break it: $Phase"
if ($Phase -eq 'Open') {
    if (Read-State $cfg 'break-it-Open.json') { throw 'Already open. Run -Phase Restore. A key can only be waved through once.' }
    if (-not $PSCmdlet.ShouldProcess($repo, 'wave a sample key through push protection as "used in tests"')) { return }
    $known = @(Get-Alerts $repo | ForEach-Object number)
    $body = @{ message = 'Fix settlement test'; content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("export const partnerKey = '$key';`n")) }
    $put = @{ Method = 'PUT'; Path = "repos/$repo/contents/src/settlement.js"; Body = $body }
    $said = ''; try { $null = Invoke-GhApi @put } catch { $said = "$_" }
    if ($said -notmatch '"placeholder_id"\s*:\s*"([^"]+)"') { throw "Expected a 409 with a placeholder. Got: $(Hide-Private $said $cfg)" }
    $id = $Matches[1]; Write-Ok 'first try: refused (409)'
    $ok = Invoke-GhApi -Method POST -Path "repos/$repo/secret-scanning/push-protection-bypasses" -Body @{ reason = 'used_in_tests'; placeholder_id = $id }
    Write-Warning "one reason, no second person: $($ok.reason)"
    $null = Invoke-GhApi @put; $null = Invoke-Desk $cfg accept $key
    $a = Wait-NewAlert $cfg $repo $known
    $open = @(Get-Alerts $repo | Where-Object state -eq 'open').Count
    Save-State $cfg 'break-it-Open.json' ([ordered]@{ ran = (Get-Date).ToString('o'); firstTry = 409; reason = $ok.reason; alert = $a.number; state = $a.state; resolution = $a.resolution; bypassed = $a.push_protection_bypassed; openAlerts = $open; keyWorks = (Invoke-Desk $cfg check $key) })
    Write-Host "  alert $($a.number): $($a.state) as $($a.resolution) · open alerts: $open · the key answers: $(Invoke-Desk $cfg check $key)" -ForegroundColor Red
    Write-Host "`nNow restore it: ./break-it.ps1 -Phase Restore" -ForegroundColor Yellow
    return
}
$hit = @(Get-Alerts $repo | Where-Object { $_.push_protection_bypassed -and $_.resolution -in 'used_in_tests', 'false_positive' })
if (-not $hit) { throw 'Nothing was waved through. Run -Phase Open first.' }
$hit | ForEach-Object { Write-Note "alert $($_.number): waved through as $($_.resolution), $($_.push_protection_bypassed_at)" }
if (-not $PSCmdlet.ShouldProcess("$repo, alert $($hit[0].number)", 'reopen it, take the key out of the file, rotate')) { return }
$r = Invoke-GhApi -Method PATCH -Path "repos/$repo/secret-scanning/alerts/$($hit[0].number)" -Body @{ state = 'open' }
Write-Ok "alert $($r.number): $($r.state) again"
$c = Invoke-GhApi -Path "repos/$repo/contents/src/settlement.js"
$null = Invoke-GhApi -Method PUT -Path "repos/$repo/contents/src/settlement.js" -Body @{ message = 'Read the key from the environment'; sha = $c.sha; content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("export const partnerKey = () => process.env.PAYOUT_KEY;`n")) }
& (Join-Path $PSScriptRoot 'rotate.ps1') -Alert $r.number -For Bypass -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg -Confirm:$false
Save-State $cfg 'break-it-Restore.json' ([ordered]@{ ran = (Get-Date).ToString('o'); found = $hit.Count; reopened = $r.state -eq 'open'; keyWorks = (Invoke-Desk $cfg check $key) })
