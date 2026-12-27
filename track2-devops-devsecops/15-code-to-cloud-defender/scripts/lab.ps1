# T2·15 · helpers for this lab. Dot-source after GitHubLab.ps1 and azure.ps1.
$script:LabRoot = Split-Path -Parent $PSScriptRoot
function Save-State { param($Config, [string] $Name, $Data) ConvertTo-Json -InputObject $Data -Depth 10 | Set-Content (Join-Path $Config.StateDir $Name) -Encoding UTF8 }
function Read-State { param($Config, [string] $Name) $f = Join-Path $Config.StateDir $Name; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Hide-Names { param($Config, [string] $Text) return $Text.Replace($Config.Org, '<test-org>') }
function Wait-For {
    param([Parameter(Mandatory)] [scriptblock] $Test, [int] $Minutes, [string] $What, [int] $Every = 10)
    $end = (Get-Date).AddMinutes($Minutes)
    do { $r = & $Test; if ($r) { return $r }; Start-Sleep -Seconds $Every } while ((Get-Date) -lt $end)
    throw "Gave up after $Minutes minutes, waiting for: $What"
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
function Start-Lab {
    # The checks every script makes first: your TEST org, your TEST subscription.
    param([string] $ScriptsDir, [switch] $Latch, [switch] $NewRepos)
    $c = Import-LabConfig -ScriptsDir $ScriptsDir
    Assert-Gh -Scopes @('repo', 'workflow', 'admin:org'); Assert-TestOrg -Config $c -IUnderstandThisIsNotATestOrg:$Latch; $null = Assert-AzLab -Config $c
    if (-not $NewRepos) { foreach ($r in $c.Repos) { if (-not (Get-LabRepo -Org $c.Org -Name $r -Topic $c.Topic)) { throw "$r is missing. Run deploy.ps1 first." } } }
    return $c
}
function Get-Alerts {
    # Open code scanning alerts on main, in the shape the tools read
    param($Config)
    foreach ($r in $Config.Repos) {
        try { $all = @(Invoke-GhApi -Path "repos/$($Config.Org)/$r/code-scanning/alerts?per_page=100&state=open&tool_name=CodeQL&ref=refs/heads/main" | ForEach-Object { $_ }) } catch { if ("$_" -match 'HTTP 404|no analysis') { continue }; throw }
        foreach ($a in $all) { [pscustomobject]@{ repo = $r; number = $a.number; rule = $a.rule.id; level = $a.rule.security_severity_level; score = $Config.Scores[$a.rule.id]; created_at = "$($a.created_at)"; file = $a.most_recent_instance.location.path } }
    }
}
function Get-Running {
    # What Azure runs right now, and which repo each image came from. The repo is read from the label on the image, not from the app's name.
    param($Config)
    foreach ($a in @(Invoke-Az @('containerapp', 'list', '-g', $Config.ResourceGroup) | ForEach-Object { $_ })) {
        $image = $a.properties.template.containers[0].image; $labels = $null
        if ($image -match '^([^.]+)\.azurecr\.io/([^@:]+)@(sha256:[0-9a-f]{64})$') { $labels = Get-ImageLabels -Registry $Matches[1] -Repository $Matches[2] -Digest $Matches[3] }
        $src = $labels.'org.opencontainers.image.source'
        [pscustomobject]@{ repo = $(if ($src) { ($src -split '/')[-1] }); app = $a.name; internet = [bool]$a.properties.configuration.ingress.external; holds = $a.tags.holds; commit = $labels.'org.opencontainers.image.revision'; digest = $(if ($image -match '@(sha256:.+)$') { $Matches[1] }) }
    }
}
