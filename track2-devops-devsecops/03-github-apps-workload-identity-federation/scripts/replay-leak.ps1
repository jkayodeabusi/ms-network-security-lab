<#
.SYNOPSIS
    T2·03 Step 7 · plays the thief with a throwaway classic token: how many of the org's private repos can it read?
.DESCRIPTION
    You make the token yourself (guide G7: classic, scope repo, 7 days) and put it in the environment variable
    T203_LEAKED_PAT of your own terminal. The script never prints, stores or sends it anywhere but api.github.com.
      -Phase Allowed      classic tokens allowed in the org: every private repo you can read is readable
      -Phase Restricted   after guide G2: 403 from the org
    Read-only. Delete the token afterwards.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [ValidateSet('Allowed', 'Restricted')] [string] $Phase)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-TestOrg -Config $cfg
if ("$env:T203_LEAKED_PAT" -notmatch '^ghp_') { throw 'Set $env:T203_LEAKED_PAT to a throwaway CLASSIC token first (it starts with ghp_).' }
$h = @{ Authorization = "Bearer $env:T203_LEAKED_PAT"; Accept = 'application/vnd.github+json'; 'User-Agent' = 'ms-security-lab' }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Step '7' "A stolen classic token against the org (phase $Phase)"
$res = [ordered]@{ phase = $Phase; ran = (Get-Date).ToString('o') }
foreach ($n in $cfg.LedgerRepo, $cfg.NotesRepo) {
    try { $null = Invoke-RestMethod -Headers $h -Uri "https://api.github.com/repos/$($cfg.Org)/$n/contents/README.md"; $code = 200 }
    catch { $code = [int]$_.Exception.Response.StatusCode }
    Write-Host "  $n : HTTP $code" -ForegroundColor $(if ($code -eq 200) { 'Red' } else { 'Green' })
    $res[$n] = $code
}
$res | ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir "leak-$Phase.json") -Encoding UTF8
