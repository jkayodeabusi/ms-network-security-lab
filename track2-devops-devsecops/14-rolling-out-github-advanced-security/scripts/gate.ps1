<#
.SYNOPSIS
    T2·14 Step 6 · a gate for NEW alerts only. Old alerts don't stop anybody's work.
.DESCRIPTION
    Puts the same ruleset on every service repo, by API. (One ruleset for the whole org needs GitHub Team.)
    Then two pull requests in a repo that still has an old alert: a normal change gets in, a new hole of the campaign's class doesn't.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $org = $cfg.Org
$repo = @(Get-Alerts $cfg | Where-Object { $_.state -eq 'open' -and $_.level -in 'high', 'critical' })[0].repo
if (-not $repo) { throw 'No repo with an old open alert left: nothing to prove here.' }
if (-not $PSCmdlet.ShouldProcess("$($cfg.Services.Count) repos", "add the gate, and open two pull requests in $repo")) { return }

Write-Step '6' 'One gate, every repo'
$j = Get-Content (Join-Path $LabRoot 'security\new-alerts-gate.json') -Raw | ConvertFrom-Json
foreach ($r in $cfg.Services) {
    $old = @(Invoke-GhApi -Path "repos/$org/$r/rulesets" | ForEach-Object { $_ } | Where-Object name -eq $j.name)[0]
    if ($old) { $null = Invoke-GhApi -Method PUT -Path "repos/$org/$r/rulesets/$($old.id)" -Body $j } else { $null = Invoke-GhApi -Method POST -Path "repos/$org/$r/rulesets" -Body $j }
    Write-Ok "$r"
}
$open = @(Get-Alerts $cfg @($repo) | Where-Object state -eq 'open').Count; $stamp = (Get-Date).ToString('MMddHHmm')
Write-Step '6' "$repo still has $open old alert(s). Two pull requests:"
$two = foreach ($f in 'opening-hours', 'new-hole') { $b = "$f-$stamp"; $sha = Push-Files $cfg $repo $b @("fixes\$f") "Add $f"; [pscustomobject]@{ what = $f; sha = $sha; pull = (New-Pull $cfg $repo $b "Add $f" 'T2·14 step 6.').number; codeql = ''; merged = $false; answer = '' } }
foreach ($t in $two) {
    $t.codeql = (Wait-Check $cfg $repo $t.sha 'CodeQL').conclusion
    # A merge right after the check can still hear "waiting for results": ask again for a minute
    for ($i = 0; $i -lt 6; $i++) { try { $null = Merge-Pull $cfg $repo $t.pull; $t.merged = $true; $t.answer = ''; break } catch { $t.answer = Hide-Names $cfg "$_"; if ($t.codeql -eq 'failure' -and $t.answer -notmatch 'waiting|expected') { break }; Start-Sleep -Seconds 10 } }
    if (-not $t.merged) { $null = Invoke-GhApi -Method PATCH -Path "repos/$org/$repo/pulls/$($t.pull)" -Body @{ state = 'closed' } }
    Write-Host ("  {0,-14} CodeQL: {1,-8} merged: {2}  {3}" -f $t.what, $t.codeql, $t.merged, ($t.answer -replace '(?s)^.*?"message"\s*:\s*"([^"]+)".*$', '$1')) -ForegroundColor $(if ($t.merged) { 'Green' } else { 'Red' })
}
Save-State $cfg 'gate.json' ([ordered]@{ ran = (Get-Date).ToString('o'); repo = $repo; oldAlertsOpen = $open; pulls = @($two) })
Write-Host "`nNext: ./break-it.ps1 -Phase Open"
