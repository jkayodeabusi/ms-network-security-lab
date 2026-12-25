# T2·14 · helpers for this lab. Dot-source after ..\..\_common\GitHubLab.ps1.
$script:LabRoot = Split-Path -Parent $PSScriptRoot

function Save-State { param($Config, [string] $Name, $Data) ConvertTo-Json -InputObject $Data -Depth 10 | Set-Content (Join-Path $Config.StateDir $Name) -Encoding UTF8 }
function Read-State { param($Config, [string] $Name) $f = Join-Path $Config.StateDir $Name; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Start-Lab {
    # The checks every script makes first.
    param([string] $ScriptsDir, [switch] $Latch, [switch] $NewRepos)
    $c = Import-LabConfig -ScriptsDir $ScriptsDir
    Assert-Gh -Scopes @('repo', 'workflow', 'admin:org'); Assert-TestOrg -Config $c -IUnderstandThisIsNotATestOrg:$Latch
    $c['Repos'] = @($c.Services) + $c.Handbook
    if (-not $NewRepos) { foreach ($r in $c.Repos) { if (-not (Get-LabRepo -Org $c.Org -Name $r -Topic $c.Topic)) { throw "$r is missing. Run deploy.ps1 first." } } }
    return $c
}
function Hide-Names { param($Config, [string] $Text) return $Text.Replace($Config.Org, '<test-org>') }
function Wait-For {
    param([Parameter(Mandatory)] [scriptblock] $Test, [int] $Minutes, [string] $What, [int] $Every = 10)
    $end = (Get-Date).AddMinutes($Minutes)
    do { $r = & $Test; if ($r) { return $r }; Start-Sleep -Seconds $Every } while ((Get-Date) -lt $end)
    throw "Gave up after $Minutes minutes, waiting for: $What"
}
function Get-Configuration { param($Config, [string] $Name) return @(Invoke-GhApi -Path "orgs/$($Config.Org)/code-security/configurations?per_page=100" | ForEach-Object { $_ } | Where-Object { $_.name -eq $Name -and $_.target_type -eq 'organization' })[0] }
function Set-Configuration {
    # Creates or updates a security configuration from security\<file>. Returns it.
    param($Config, [string] $File)
    $j = Get-Content (Join-Path $script:LabRoot "security\$File") -Raw | ConvertFrom-Json; $old = Get-Configuration $Config $j.name
    if ($old) { $null = Invoke-GhApi -Method PATCH -Path "orgs/$($Config.Org)/code-security/configurations/$($old.id)" -Body $j } else { $null = Invoke-GhApi -Method POST -Path "orgs/$($Config.Org)/code-security/configurations" -Body $j }
    return Get-Configuration $Config $j.name
}
function Get-Attached {
    # What GitHub says about each lab repo: name, configuration, status.
    param($Config)
    foreach ($r in $Config.Repos) {
        $x = Invoke-GhApi -Path "repos/$($Config.Org)/$r/code-security-configuration" -AllowNotFound
        [pscustomobject]@{ repo = $r; configuration = $x.configuration.name; status = $(if ($x) { $x.status } else { 'none' }) }
    }
}
function Join-Configuration {
    # Attaches a configuration to the named lab repos only, never to "all", and waits until GitHub is done.
    param($Config, $Configuration, [string[]] $Repos)
    $ids = @($Repos | ForEach-Object { (Invoke-GhApi -Path "repos/$($Config.Org)/$_").id })
    $null = Invoke-GhApi -Method POST -Path "orgs/$($Config.Org)/code-security/configurations/$($Configuration.id)/attach" -Body @{ scope = 'selected'; selected_repository_ids = $ids }
    return Wait-For -Minutes 5 -What 'the configuration to settle' -Every 5 -Test {
        $s = @(Get-Attached $Config | Where-Object { $Repos -contains $_.repo })
        if (-not ($s | Where-Object { $_.status -in 'attaching', 'updating', 'none' -or $_.configuration -ne $Configuration.name })) { , $s }
    }
}
function Get-Alerts {
    # Code scanning alerts of the lab repos, in the shape the tools read. No people's names: a dismissal is by a bot or by a person.
    param($Config, [string[]] $Repos = $Config.Services)
    foreach ($r in $Repos) {
        try { $all = @(Invoke-GhApi -Path "repos/$($Config.Org)/$r/code-scanning/alerts?per_page=100&ref=refs/heads/main" | ForEach-Object { $_ }) } catch { if ("$_" -match 'HTTP 404|no analysis') { continue }; throw }
        foreach ($a in $all) {
            [pscustomobject]@{ repo = $r; number = $a.number; rule = $a.rule.id; level = $a.rule.security_severity_level; state = $a.state; file = $a.most_recent_instance.location.path; created_at = "$($a.created_at)"
                               fixed_at = $a.fixed_at; dismissed_at = $a.dismissed_at; dismissed_by = $(if (-not $a.dismissed_by) { $null } elseif ($a.dismissed_by.type -eq 'Bot') { $a.dismissed_by.login } else { '<a person>' }); reason = $a.dismissed_reason; comment = $a.dismissed_comment; team = (Get-Owner $r) }
        }
    }
}
function Get-Owner { param([string] $Repo) $l = @(Get-Content (Join-Path $script:LabRoot "repos\$Repo\.github\CODEOWNERS"))[0]; return ($l -split '/')[-1].Trim() }
function Invoke-Tool { param([string] $Tool, [string[]] $Arguments) Invoke-Native { & node (Join-Path $script:LabRoot "tools\$Tool") @Arguments }; if ($LASTEXITCODE -ne 0) { throw "$Tool failed" } }
function Wait-Scan {
    # CodeQL has read JavaScript for this commit on this ref.
    param($Config, [string] $Repo, [string] $Ref, [string] $Sha)
    $null = Wait-For -Minutes $Config.ScanWaitMinutes -What "the scan of $Repo ($Ref)" -Test {
        try { @(Invoke-GhApi -Path "repos/$($Config.Org)/$Repo/code-scanning/analyses?ref=$Ref&per_page=30" | ForEach-Object { $_ } | Where-Object { $_.commit_sha -eq $Sha -and $_.category -match 'javascript' })[0] } catch { $null }
    }
}
# CodeQL's check says 'neutral' first and changes its answer when every language is in, so neutral means: wait.
function Wait-Check { param($Config, [string] $Repo, [string] $Sha, [string] $Name) return Wait-For -Minutes $Config.ScanWaitMinutes -What "check '$Name' in $Repo" -Test { @((Invoke-GhApi -Path "repos/$($Config.Org)/$Repo/commits/$Sha/check-runs?check_name=$Name").check_runs | Where-Object { $_.status -eq 'completed' -and $_.conclusion -ne 'neutral' })[0] } }
function Push-Files {
    # Copies folders onto a branch and pushes. -Existing: the branch is there already (Autofix made it). Returns the commit.
    param($Config, [string] $Repo, [string] $Branch, [string[]] $Folders, [string] $Message, [switch] $Existing)
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('lab-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        Invoke-Native { & git clone --quiet "https://github.com/$($Config.Org)/$Repo.git" $tmp } | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'git clone failed. Run: gh auth setup-git' }
        if ($Existing) { Invoke-Native { & git -C $tmp switch --quiet $Branch } | Out-Null } else { Invoke-Native { & git -C $tmp switch --quiet -c $Branch } | Out-Null }
        foreach ($f in $Folders) { Copy-Item -Path (Join-Path $script:LabRoot "$f\*") -Destination $tmp -Recurse -Force }
        Invoke-Native { & git -C $tmp add -A } | Out-Null
        Invoke-Native { & git -C $tmp -c user.name=ms-security-lab -c user.email=lab@users.noreply.github.com commit --quiet -m $Message } | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "nothing to commit for $Repo $Branch" }
        Invoke-Native { & git -C $tmp push --quiet origin HEAD } | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "git push of $Branch to $Repo failed" }
        return (& git -C $tmp rev-parse HEAD).Trim()
    } finally { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
}
function New-Pull { param($Config, [string] $Repo, [string] $Branch, [string] $Title, [string] $Body) return Invoke-GhApi -Method POST -Path "repos/$($Config.Org)/$Repo/pulls" -Body @{ title = $Title; head = $Branch; base = 'main'; body = $Body } }
function Merge-Pull { param($Config, [string] $Repo, [int] $Number) return (Invoke-GhApi -Method PUT -Path "repos/$($Config.Org)/$Repo/pulls/$Number/merge" -Body @{ merge_method = 'squash' }).sha }
function Start-Helper {
    # Runs the "tidy-alerts" helper in the given repos and returns the lines it printed.
    param($Config, [string[]] $Repos)
    $since = (Get-Date).AddSeconds(-5)
    foreach ($r in $Repos) { $null = Invoke-GhApi -Method POST -Path "repos/$($Config.Org)/$r/actions/workflows/tidy-alerts.yml/dispatches" -Body @{ ref = 'main' } }
    foreach ($r in $Repos) {
        $run = Wait-Run -Repo "$($Config.Org)/$r" -Workflow 'tidy-alerts.yml' -Since $since -TimeoutSeconds 300
        if (-not $run -or $run.status -ne 'completed') { throw "the helper in $r didn't finish" }
        (Get-RunLog "$($Config.Org)/$r" $run.id) -split "`n" | Where-Object { $_ -match 'Z TIDY (.+)$' } | ForEach-Object { $null = $_ -match 'Z TIDY (.+)$'; "${r}: $(Hide-Names $Config $Matches[1].Trim())" }
    }
}
