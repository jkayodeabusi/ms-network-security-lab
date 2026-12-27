<#
.SYNOPSIS
    T2·18 Step 7 · compiles the real agentic workflow, and four unsafe versions of it. No AI runs, and nothing is sent to your repos.
.DESCRIPTION
    Works in a temporary folder. It keeps the compiled file and the compiler's answers in state/compile/.
    Needs GitHub's extension, which you install once yourself: gh extension install github/gh-aw
.EXAMPLE
    ./compile.ps1
#>
[CmdletBinding()] param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$root = Split-Path -Parent $PSScriptRoot
if (-not (Invoke-Native { & gh extension list } | Out-String).Contains('github/gh-aw')) { throw 'Install it first: gh extension install github/gh-aw' }
$out = Join-Path $root 'state\compile'; $null = New-Item -ItemType Directory -Force $out
$md = (Get-Content (Join-Path $root 'repos\pellwood-app\.github\workflows\triage.md') -Raw -Encoding UTF8) -replace "`r`n", "`n"
$tries = @(
    @{ id = 'ours';         want = $true;  text = 'our workflow';                                 from = '';                                         to = '' }
    @{ id = 'no-decision';  want = $false; text = 'strangers may write, shell not mentioned';     from = '(?m)^  (bash|cli-proxy): .*\n';           to = '' }
    @{ id = 'agent-writes'; want = $false; text = 'the AI itself gets issues: write';             from = '(?m)^  issues: read.*$';                  to = '  issues: write' }
    @{ id = 'any-website';  want = $false; text = 'the AI may talk to every website';             from = '(?m)^network: defaults$';                 to = "network:`n  allowed: ['*']" }
    @{ id = 'close-all';    want = $true;  text = 'wishes: close ANY issue, 50 times';            from = '(?m)^safe-outputs:$';                     to = "safe-outputs:`n  close-issue:`n    target: '*'`n    max: 50" }
)
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('lab-' + [guid]::NewGuid().ToString('N').Substring(0, 8)); $bad = @()
$ver = ((Invoke-Native { & gh aw version } | Out-String) -split "`n")[0].Trim()
Write-Step '7' "Compile triage.md, strict · $ver"
try {
    foreach ($t in $tries) {
        $dir = Join-Path $tmp $t.id; $wf = Join-Path $dir '.github\workflows'; $null = New-Item -ItemType Directory -Force $wf
        $new = if ($t.from) { $md -replace $t.from, $t.to } else { $md }
        if ($t.from -and $new -eq $md) { throw "$($t.id): nothing was changed in triage.md" }
        [IO.File]::WriteAllText((Join-Path $wf 'triage.md'), $new)
        Push-Location $dir
        try {
            Invoke-Native { & git init --quiet } | Out-Null
            $log = Invoke-Native { & gh aw compile triage --strict --no-check-update } | Out-String; $ok = $LASTEXITCODE -eq 0
        } finally { Pop-Location }
        $log | Set-Content (Join-Path $out "$($t.id).txt") -Encoding UTF8
        if ($t.id -eq 'ours' -and $ok) { Copy-Item (Join-Path $wf 'triage.lock.yml') $out -Force }
        $why = if ($log -match 'strict mode: (.+?)(\. |; |\r?\n)') { $Matches[1] } else { 'see the log' }
        Write-Host ('  {0,-9} {1}' -f $(if ($ok) { 'compiles' } else { 'REFUSED' }), $t.text) -ForegroundColor $(if ($ok -eq $t.want) { 'Green' } else { 'Red' })
        if (-not $ok) { Write-Note "           $why" }
        if ($ok -ne $t.want) { $bad += $t.id }
    }
} finally { for ($i = 1; (Test-Path $tmp) -and $i -le 5; $i++) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue; if (Test-Path $tmp) { Start-Sleep -Seconds 1 } } }

$lock = Join-Path $out 'triage.lock.yml'
if (Test-Path $lock) {
    $lines = Get-Content $lock -Encoding UTF8; $jobs = [ordered]@{}; $job = ''; $in = $false; $go = $false
    foreach ($l in $lines) {
        if ($l -eq 'jobs:') { $go = $true; continue }; if (-not $go) { continue }
        if ($l -match '^  ([a-z_]+):\s*$') { $job = $Matches[1]; $jobs[$job] = @(); $in = $false }
        elseif ($l -match '^    permissions:') { $in = $true } elseif ($l -match '^    \S') { $in = $false }
        elseif ($in -and $l -match '^      ([a-z-]+): (read|write)') { $jobs[$job] += "$($Matches[1]): $($Matches[2])" }
    }
    Write-Step '7' "$(($md.TrimEnd() -split "`n").Count) lines of Markdown became $($lines.Count) lines of workflow, in $($jobs.Count) jobs"
    foreach ($j in $jobs.Keys) { Write-Host ('  {0,-15} {1}' -f $j, $(if ($jobs[$j]) { $jobs[$j] -join ', ' } else { 'no rights' })) }
    if (@($jobs['agent']) -match 'write') { $bad += 'the agent job can write' } else { Write-Ok 'the job with the AI in it can only read' }
}
if ($bad) { throw "Not as expected: $($bad -join ', ')" }
Write-Note "the last one compiles. The compiler checks how you ask, not what you ask for"
