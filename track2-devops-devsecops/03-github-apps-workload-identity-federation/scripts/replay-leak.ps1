<#
.SYNOPSIS
    T2·03 Step 7 · plays the thief with a throwaway classic token: how many of the org's private repos can it read?
.DESCRIPTION
    You make the token yourself (guide G7: classic, scope repo, 7 days). The script asks for it, hidden, and never prints,
    stores or sends it anywhere but api.github.com. (It uses $env:T203_LEAKED_PAT instead if you set that.)
      -Phase Both         the default: Allowed, a pause while you do guide G2, then Restricted
      -Phase Allowed      classic tokens allowed in the org: every private repo you can read is readable
      -Phase Restricted   after guide G2: 403 from the org
    Read-only. Delete the token afterwards. Exit code 1 if an answer isn't the expected one.
#>
[CmdletBinding()]
param([ValidateSet('Both', 'Allowed', 'Restricted')] [string] $Phase = 'Both')

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-TestOrg -Config $cfg
$pat = "$env:T203_LEAKED_PAT"
if (-not $pat) { $pat = [Net.NetworkCredential]::new('', (Read-Host 'Paste the throwaway classic token (hidden)' -AsSecureString)).Password.Trim() }
if ($pat -notmatch '^ghp_') { throw 'That is not a CLASSIC token (it starts with ghp_). Nothing was tested.' }
$h = @{ Authorization = "Bearer $pat"; Accept = 'application/vnd.github+json'; 'User-Agent' = 'ms-security-lab' }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$expected = @{ Allowed = 200; Restricted = 403 }; $bad = 0

foreach ($ph in $(if ($Phase -eq 'Both') { 'Allowed', 'Restricted' } else { $Phase })) {
    if ($Phase -eq 'Both' -and $ph -eq 'Restricted') {
        $null = Read-Host "`nNow restrict classic tokens for the org (guide G2, item 2) and save. Then press Enter"
    }
    Write-Step '7' "A stolen classic token against the org (phase $ph)"
    $res = [ordered]@{ phase = $ph; ran = (Get-Date).ToString('o') }
    foreach ($n in $cfg.LedgerRepo, $cfg.NotesRepo) {
        $why = ''
        try { $null = Invoke-RestMethod -Headers $h -Uri "https://api.github.com/repos/$($cfg.Org)/$n/contents/README.md"; $code = 200 }
        catch { $code = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }   # 0 = no answer from GitHub
            if ("$($_.ErrorDetails.Message)" -match '"message"\s*:\s*"([^"]+)"') { $why = $Matches[1] -replace [regex]::Escape($cfg.Org), '<test-org>' } }
        if ($code -ne $expected[$ph]) { $bad++ }
        Write-Host "  $n : HTTP $code (expected $($expected[$ph]))" -ForegroundColor $(if ($code -eq 200) { 'Red' } else { 'Green' })
        if ($why) { Write-Host "      GitHub says: $why"; $res['message'] = $why }
        $res[$n] = $code
    }
    if ($ph -eq 'Restricted' -and $res[$cfg.LedgerRepo] -eq 200) { Write-Host '  Still open: the org page is probably on Allow. Pick Restrict, click Save, reload the page to check, then run -Phase Restricted.' -ForegroundColor Yellow }
    $res | ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir "leak-$ph.json") -Encoding UTF8
}
Write-Host "`nNow delete the token: github.com/settings/tokens"
exit $(if ($bad) { 1 } else { 0 })
