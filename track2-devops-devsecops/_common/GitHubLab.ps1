# Track 2 · shared helpers for the GitHub labs (T2·05, T2·06). Dot-sourced by each lab's scripts.
# Everything goes through the GitHub CLI (`gh`), signed in as you. Works in Windows PowerShell 5.1 and PowerShell 7.
# Safety: every write is refused unless the target org passes Assert-TestOrg, and every repo the labs create carries a
# topic (ms-security-lab-<code>) so re-runs and teardown only ever touch repos the lab made.

$ErrorActionPreference = 'Stop'
$script:ApiVersion = '2026-03-10'   # X-GitHub-Api-Version the REST docs ask for (checked 2026-12-16)
$OutputEncoding = New-Object System.Text.UTF8Encoding $false   # JSON piped to gh keeps non-ASCII characters (PS 5.1)
# PS 5.1: arrays read back from JSON re-serialize as {"value": [...], "Count": n} unless this type data is removed
Remove-TypeData System.Array -ErrorAction SilentlyContinue
# A UTF-8 console (code page 65001) puts a BOM in front of piped text, and GitHub answers 400 'Problems parsing JSON' (seen live 2026-12-24)
try { [Console]::InputEncoding = New-Object System.Text.UTF8Encoding $false } catch { }
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false } catch { }   # and gh's UTF-8 output reads back correctly

function Invoke-Native {
    # Windows PowerShell 5.1 turns a native tool's stderr into terminating errors when ErrorActionPreference is Stop.
    # Run gh/git with Continue, return stdout+stderr as plain strings; the caller checks $LASTEXITCODE.
    # -DataOnly: when the command worked, drop stderr. gh prints tips there ("hint: ..."), and they aren't JSON (seen live 2026-12-25).
    param([Parameter(Mandatory)] [scriptblock] $Command, [switch] $DataOnly)
    $eap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $all = @(& $Command 2>&1)
        if ($DataOnly -and $LASTEXITCODE -eq 0) { $all = @($all | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }) }
        $all | ForEach-Object { "$_" }
    } finally { $ErrorActionPreference = $eap }
}
function Write-Step { param([string] $Id, [string] $Text) Write-Host ''; Write-Host "Step $Id · $Text" -ForegroundColor Cyan }
function Write-Ok   { param([string] $Text) Write-Host "  OK  $Text" -ForegroundColor Green }
function Write-Note { param([string] $Text) Write-Host "  ..  $Text" -ForegroundColor DarkGray }

function Import-LabConfig {
    param([Parameter(Mandatory)] [string] $ScriptsDir)
    $cfg = Import-PowerShellDataFile -Path (Join-Path $ScriptsDir 'config.psd1')
    # Your real org name lives in config.local.psd1 (git-ignored, never pushed). Any key in it overrides config.psd1.
    $local = Join-Path $ScriptsDir 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if (-not $cfg.Org -or $cfg.Org -like '<*>') { throw "config: set Org to your TEST organization in $local (copy the Org line from config.psd1)." }
    $state = Join-Path (Split-Path -Parent $ScriptsDir) 'state'
    if (-not (Test-Path $state)) { New-Item -ItemType Directory -Path $state -WhatIf:$false | Out-Null }
    $cfg['StateDir'] = $state
    return $cfg
}

function Assert-Gh {
    # gh installed, signed in, and holding the scopes this script needs.
    param([string[]] $Scopes = @('repo', 'workflow'))
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
        throw 'GitHub CLI (gh) not found. Install it from https://cli.github.com, then run: gh auth login'
    }
    $status = (Invoke-Native { & gh auth status } | Out-String)
    if ($LASTEXITCODE -ne 0) { throw "gh is not signed in. Run: gh auth login`n$status" }
    $missing = @($Scopes | Where-Object { $status -notmatch [regex]::Escape("'$_'") })
    if ($missing) { throw "gh token lacks scope(s): $($missing -join ', '). Run: gh auth refresh -s $($missing -join ',')" }
}

function Assert-TestOrg {
    param([Parameter(Mandatory)] $Config, [switch] $IUnderstandThisIsNotATestOrg)
    $org = $Config.Org
    $null = Invoke-GhApi -Path "orgs/$org"   # throws if the org doesn't exist or you can't see it
    $latch = $Config.TestOrgMustContain
    if ($latch -and ($org -notlike "*$latch*") -and -not $IUnderstandThisIsNotATestOrg) {
        throw "Org '$org' doesn't contain '$latch'. This lab changes repos and settings: run it in a test org, or pass -IUnderstandThisIsNotATestOrg."
    }
}

function Invoke-GhApi {
    # Thin wrapper over `gh api`. Body (hashtable) is sent as JSON on stdin. Returns parsed JSON, or $null for 204.
    param(
        [Parameter(Mandatory)] [string] $Path,
        [ValidateSet('GET', 'POST', 'PUT', 'PATCH', 'DELETE')] [string] $Method = 'GET',
        $Body,
        [switch] $Paginate,
        [switch] $AllowNotFound
    )
    $ghArgs = @('api', '-X', $Method, '-H', "X-GitHub-Api-Version: $script:ApiVersion", '-H', 'Accept: application/vnd.github+json', $Path)
    if ($Paginate) { $ghArgs += '--paginate' }
    if ($null -ne $Body) {
        $json = $Body | ConvertTo-Json -Depth 20 -Compress
        # Escape every non-ASCII character as \uXXXX: PS 5.1 can turn them into '?' on the pipe to gh (seen live 2026-12-16)
        $json = [regex]::Replace($json, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
        $out = Invoke-Native -DataOnly { $json | & gh @($ghArgs + @('--input', '-')) }
    } else {
        $out = Invoke-Native -DataOnly { & gh @ghArgs }
    }
    $text = ($out | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) {
        if ($AllowNotFound -and $text -match 'HTTP 404') { return $null }
        throw "gh api $Method $Path failed: $text"
    }
    if (-not $text) { return $null }
    if ($Paginate) { $text = $text -replace '\]\s*\[', ',' }   # --paginate concatenates JSON arrays
    return ($text | ConvertFrom-Json)
}

function Get-LabRepo {
    # Returns the repo object if it exists AND carries the lab topic; throws if it exists without it (not ours).
    param([Parameter(Mandatory)] [string] $Org, [Parameter(Mandatory)] [string] $Name, [Parameter(Mandatory)] [string] $Topic)
    $r = Invoke-GhApi -Path "repos/$Org/$Name" -AllowNotFound
    if (-not $r) { return $null }
    $topics = @((Invoke-GhApi -Path "repos/$Org/$Name/topics").names)
    if ($topics -notcontains $Topic) {
        throw "Repo $Org/$Name already exists and is not a lab repo (no '$Topic' topic). Rename it or pick another org. Nothing was changed."
    }
    return $r
}

function Publish-LabRepo {
    # Create (or update) a lab repo from a local folder. Replaces __ORG__ in text files with the real org name.
    # Uses a temp git clone, so your working copy is never touched. -Tag also creates/moves a lightweight release tag.
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)] [string] $Org,
        [Parameter(Mandatory)] [string] $Name,
        [Parameter(Mandatory)] [string] $SourceDir,
        [Parameter(Mandatory)] [string] $Topic,
        [ValidateSet('public', 'private', 'internal')] [string] $Visibility = 'public',
        [string] $Message = 'Lab content',
        [string] $Tag,
        [scriptblock] $BeforeCommit   # runs inside the temp clone after the copy, e.g. { gh actions-lock }
    )
    $existing = Get-LabRepo -Org $Org -Name $Name -Topic $Topic
    if (-not $PSCmdlet.ShouldProcess("$Org/$Name", 'create or update lab repo')) { return }
    if (-not $existing) {
        $null = Invoke-GhApi -Method POST -Path "orgs/$Org/repos" -Body @{ name = $Name; visibility = $Visibility; auto_init = $true
                                                                           description = "ms-network-security-lab · $Topic (safe to delete)" }
        $null = Invoke-GhApi -Method PUT -Path "repos/$Org/$Name/topics" -Body @{ names = @($Topic) }
        Write-Ok "created $Org/$Name ($Visibility)"
    }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("lab-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        Invoke-Native { & git clone --quiet "https://github.com/$Org/$Name.git" $tmp } | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "git clone of $Org/$Name failed. Run: gh auth setup-git" }
        Get-ChildItem -LiteralPath $SourceDir -Force | Copy-Item -Destination $tmp -Recurse -Force   # -Force: include .github
        Get-ChildItem -Path $tmp -Recurse -File -Include *.yml, *.yaml, *.md, *.json |
            Where-Object { $_.FullName -notmatch '\\\.git\\' } | ForEach-Object {
                $t = [IO.File]::ReadAllText($_.FullName)
                if ($t.Contains('__ORG__')) { [IO.File]::WriteAllText($_.FullName, $t.Replace('__ORG__', $Org)) }
            }
        Push-Location $tmp
        try {
            if ($BeforeCommit) { & $BeforeCommit }
            Invoke-Native { & git add -A } | Out-Null
            Invoke-Native { & git -c user.name='ms-security-lab' -c user.email='lab@users.noreply.github.com' commit --quiet -m $Message } | Out-Null
            Invoke-Native { & git push --quiet origin HEAD } | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "git push to $Org/$Name failed." }
            if ($Tag) {
                Invoke-Native { & git tag -f $Tag; & git push --quiet --force origin "refs/tags/$Tag" } | Out-Null
                if ($LASTEXITCODE -ne 0) { throw "pushing tag $Tag to $Org/$Name failed." }
            }
            $sha = (& git rev-parse HEAD).Trim()
        } finally { Pop-Location }
        Write-Ok "pushed $Org/$Name @ $($sha.Substring(0,7))$(if ($Tag) { " (tag $Tag)" })"
        return $sha
    } finally { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
}

function Install-ActionsLock {
    # The GitHub CLI extension that writes .github/workflows/actions.lock (facts T2·06 P2).
    [CmdletBinding(SupportsShouldProcess)] param()
    $have = (Invoke-Native { & gh extension list } | Out-String) -match 'gh-actions-lock'
    if (-not $have -and $PSCmdlet.ShouldProcess('github/gh-actions-lock', 'gh extension install')) {
        Invoke-Native { & gh extension install github/gh-actions-lock } | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'gh extension install github/gh-actions-lock failed.' }
        Write-Ok 'installed gh extension github/gh-actions-lock'
    }
}
function Invoke-ActionsLock {
    # Run in a repo root: writes .github/workflows/actions.lock for every workflow.
    Invoke-Native { & gh actions-lock } | ForEach-Object { Write-Note "$_" }
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path '.github/workflows/actions.lock')) { throw 'gh actions-lock did not write .github/workflows/actions.lock' }
}
function Get-OrgSnapshot {
    # Read-only: every org Actions setting T2·06 changes, so teardown can put them back.
    param([Parameter(Mandatory)] [string] $Org)
    $s = [ordered]@{ taken = (Get-Date).ToString('o') }
    $s.permissions = Invoke-GhApi -Path "orgs/$Org/actions/permissions"
    if ($s.permissions.allowed_actions -eq 'selected') { $s.selected_actions = Invoke-GhApi -Path "orgs/$Org/actions/permissions/selected-actions" }
    $s.workflow = Invoke-GhApi -Path "orgs/$Org/actions/permissions/workflow"
    $s.fork_approval = Invoke-GhApi -Path "orgs/$Org/actions/permissions/fork-pr-contributor-approval" -AllowNotFound
    $s.self_hosted = Invoke-GhApi -Path "orgs/$Org/actions/permissions/self-hosted-runners" -AllowNotFound
    return $s
}
function Get-LatestRun {
    param([Parameter(Mandatory)] [string] $Repo, [Parameter(Mandatory)] [string] $Workflow, [datetime] $Since = [datetime]'2000-01-01')
    $runs = (Invoke-GhApi -Path "repos/$Repo/actions/workflows/$Workflow/runs?per_page=10").workflow_runs
    $after = [DateTimeOffset]$Since
    return @($runs | Where-Object { [DateTimeOffset]$_.created_at -ge $after } | Sort-Object { [DateTimeOffset]$_.created_at } -Descending)[0]
}

function Wait-Run {
    # Waits for the newest run of a workflow (created after -Since) to complete. Returns the run object or $null.
    param([Parameter(Mandatory)] [string] $Repo, [Parameter(Mandatory)] [string] $Workflow,
          [datetime] $Since = [datetime]'2000-01-01', [int] $TimeoutSeconds = 900)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    do {
        $run = Get-LatestRun -Repo $Repo -Workflow $Workflow -Since $Since
        if ($run -and $run.status -eq 'completed') { return $run }
        Start-Sleep -Seconds 10
    } while ((Get-Date) -lt $deadline)
    return $run
}

function Get-RunLog {
    # Full plain-text log of a run (all jobs), via the CLI.
    param([Parameter(Mandatory)] [string] $Repo, [Parameter(Mandatory)] [long] $RunId)
    return (Invoke-Native { & gh run view $RunId -R $Repo --log } | Out-String)
}

function New-ResultTable { return New-Object System.Collections.Generic.List[object] }
function Add-Result {
    param($Table, [string] $Step, [string] $Check, [ValidateSet('PASS', 'FAIL', 'INFO', 'SKIP')] [string] $Result, [string] $Detail = '')
    $Table.Add([pscustomobject]@{ Step = $Step; Check = $Check; Result = $Result; Detail = $Detail })
}
function Show-Results {
    param($Table, [string] $SavePath)
    $Table | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Host
    if ($SavePath) { $Table | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Set-Content -Path $SavePath -Encoding UTF8 }
    $fails = @($Table | Where-Object Result -eq 'FAIL').Count
    if ($fails) { Write-Host "$fails check(s) FAILED." -ForegroundColor Red } else { Write-Host 'All checks PASS (INFO/SKIP lines are evidence, not failures).' -ForegroundColor Green }
    return $fails
}
