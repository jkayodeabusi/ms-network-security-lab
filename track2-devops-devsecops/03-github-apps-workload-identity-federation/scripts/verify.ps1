<#
.SYNOPSIS
    T2·03 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
.DESCRIPTION
    The org's token policy has no read API for you (facts P7), so Step 2 is proven by trying: replay-leak.ps1.
    Needs: gh with scopes repo, admin:org.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
$org = $cfg.Org; $T = New-ResultTable; $root = Split-Path -Parent $PSScriptRoot
function Read-State([string] $n) { $f = Join-Path $cfg.StateDir $n; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

foreach ($n in $cfg.LedgerRepo, $cfg.NotesRepo, $cfg.BotRepo) {
    $r = Invoke-GhApi -Path "repos/$org/$n" -AllowNotFound; Add-Bool '3' "$n exists and is private" ($r -and $r.private)
}
$want = Get-Content (Join-Path $root 'app\expected-installation.json') -Raw | ConvertFrom-Json
$i = @((Invoke-GhApi -Path "orgs/$org/installations?per_page=100").installations | Where-Object app_slug -eq $cfg.AppSlug)[0]
if (-not $i) { Add-Result $T '4' 'GitHub App installed' 'SKIP' 'guide G4' }
else {
    $have = (@($i.permissions.PSObject.Properties | ForEach-Object { "$($_.Name):$($_.Value)" }) | Sort-Object) -join ', '
    $exp = (@($want.permissions.PSObject.Properties | ForEach-Object { "$($_.Name):$($_.Value)" }) | Sort-Object) -join ', '
    Add-Bool '4' 'app has only the permissions in app/' ($have -eq $exp) $have
    Add-Bool '4' 'app sees selected repos only' ($i.repository_selection -eq $want.repository_selection) $i.repository_selection
}
$sec = @((Invoke-GhApi -Path "repos/$org/$($cfg.BotRepo)/actions/secrets").secrets | Where-Object { $_ })
Add-Bool '5' 'no secret in the robot repo' (-not $sec) "$($sec.Count) secret(s)"

$p = Read-State 'prove-app.json'
if (-not $p) { Add-Result $T '6' 'robot without a key' 'SKIP' 'prove-app.ps1 not run' }
else {
    $m = @($p.'release-notes.yml'.marks)
    Add-Bool '6' 'trusted run reaches exactly 1 repo' ($m -contains 'T203-REPOS-REACHABLE=1')
    Add-Bool '6' 'trusted run reads the ledger' ($m -contains 'T203-LEDGER-READ')
    Add-Bool '6' "trusted run can't see the notes repo" ($m -contains 'T203-NOTES-REFUSED')
    Add-Bool '6' "trusted run can't write" ($m -contains 'T203-WRITE-REFUSED')
    Add-Bool '6' 'the untrusted copy gets no token' (@($p.'untrusted-copy.yml'.marks) -contains 'T203-COPY-REFUSED')
}
foreach ($x in @(@('Allowed', 200), @('Restricted', 403))) {
    $l = Read-State "leak-$($x[0]).json"
    if (-not $l) { Add-Result $T '7' "stolen classic token, $($x[0])" 'SKIP' "replay-leak.ps1 -Phase $($x[0]) not run"; continue }
    Add-Bool '7' "stolen classic token, $($x[0]): HTTP $($x[1])" ($l.($cfg.LedgerRepo) -eq $x[1] -and $l.($cfg.NotesRepo) -eq $x[1])
}
Add-Result $T '8' 'Azure DevOps service connections' 'INFO' 'run convert-service-connections.ps1 without -Convert: no line should say SECRET'
exit (Show-Results $T (Join-Path $cfg.StateDir 'verify.txt'))
