# T2·13 · helpers for this lab. Dot-source after ..\..\_common\GitHubLab.ps1.
$script:LabRoot = Split-Path -Parent $PSScriptRoot

function Save-State { param($Config, [string] $Name, $Data) $Data | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $Config.StateDir $Name) -Encoding UTF8 }
function Read-State { param($Config, [string] $Name) $f = Join-Path $Config.StateDir $Name; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Start-Lab {
    # The checks every script makes first. Returns the config, with Full = org/repo.
    param([string] $ScriptsDir, [switch] $Latch, [switch] $NewRepo)
    $c = Import-LabConfig -ScriptsDir $ScriptsDir
    Assert-Gh -Scopes @('repo', 'workflow'); Assert-TestOrg -Config $c -IUnderstandThisIsNotATestOrg:$Latch
    $c['Full'] = "$($c.Org)/$($c.Repo)"
    if (-not $NewRepo -and -not (Get-LabRepo -Org $c.Org -Name $c.Repo -Topic $c.Topic)) { throw 'Run deploy.ps1 first.' }
    return $c
}
function Wait-For {
    # Calls -Test every -Every seconds until it returns something.
    param([Parameter(Mandatory)] [scriptblock] $Test, [int] $Minutes, [string] $What, [int] $Every = 10)
    $end = (Get-Date).AddMinutes($Minutes)
    do { $r = & $Test; if ($r) { return $r }; Start-Sleep -Seconds $Every } while ((Get-Date) -lt $end)
    throw "Gave up after $Minutes minutes, waiting for: $What"
}
function Wait-Workflow {
    # The run of one workflow for one exact commit.
    param($Config, [string] $File, [string] $Sha, [string] $Trigger)
    return Wait-For -Minutes $Config.ScanWaitMinutes -What "$File on $($Sha.Substring(0, 7))" -Test {
        @((Invoke-GhApi -Path "repos/$($Config.Full)/actions/workflows/$File/runs?head_sha=$Sha&event=$Trigger&per_page=5").workflow_runs | Where-Object status -eq 'completed')[0]
    }
}
function Rename-Seeds {
    # The old lists of packages are stored as *.seed, so GitHub doesn't raise hundreds of alerts on the labs repo itself. Here they get their real names.
    param([string] $Dir) Get-ChildItem -Path $Dir -Recurse -File -Filter *.seed | ForEach-Object { Move-Item -LiteralPath $_.FullName -Destination ($_.FullName -replace '\.seed$', '') -Force }
}
function Push-Fix {
    # Copies folders from fixes\ onto a branch and pushes it. Returns the commit.
    param($Config, [string] $Branch, [string[]] $Fixes, [string] $Message, [switch] $Existing)
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('lab-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        Invoke-Native { & git clone --quiet "https://github.com/$($Config.Full).git" $tmp } | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'git clone failed. Run: gh auth setup-git' }
        Push-Location $tmp
        try {
            if ($Existing) { Invoke-Native { & git switch --quiet $Branch } | Out-Null } else { Invoke-Native { & git switch --quiet -c $Branch } | Out-Null }
            foreach ($f in $Fixes) { Get-ChildItem -LiteralPath (Join-Path $script:LabRoot "fixes\$f") -Force | Copy-Item -Destination $tmp -Recurse -Force }
            Rename-Seeds $tmp
            Invoke-Native { & git add -A } | Out-Null
            Invoke-Native { & git -c user.name=ms-security-lab -c user.email=lab@users.noreply.github.com commit --quiet -m $Message } | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "nothing to commit for $Branch" }
            Invoke-Native { & git push --quiet origin HEAD } | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "git push of $Branch failed" }
            return (& git rev-parse HEAD).Trim()
        } finally { Pop-Location }
    } finally { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
}
function New-Pull {
    param($Config, [string] $Branch, [string] $Title, [string] $Body = 'T2·13 lab.')
    return Invoke-GhApi -Method POST -Path "repos/$($Config.Full)/pulls" -Body @{ title = $Title; head = $Branch; base = 'main'; body = $Body }
}
function Merge-Pull {
    # Returns the merge commit, or throws with GitHub's answer.
    param($Config, [int] $Number) return (Invoke-GhApi -Method PUT -Path "repos/$($Config.Full)/pulls/$Number/merge" -Body @{ merge_method = 'squash' }).sha
}
function Close-Pull { param($Config, [int] $Number) $null = Invoke-GhApi -Method PATCH -Path "repos/$($Config.Full)/pulls/$Number" -Body @{ state = 'closed' } }
function Get-DependencyAlerts {
    param($Config, [string] $State = 'open')
    return @(Invoke-GhApi -Paginate -Path "repos/$($Config.Full)/dependabot/alerts?state=$State&per_page=100" | ForEach-Object { $_ })
}
function Wait-AlertCount {
    # GitHub finds alerts in the background. We wait until three answers in a row are the same (and, with -Below, under that number).
    param($Config, [int] $Below = [int]::MaxValue, [int] $AtLeast = 0)
    $script:last = -1; $script:same = 0
    return Wait-For -Minutes $Config.AlertWaitMinutes -Every 30 -What 'a steady number of alerts' -Test {
        $a = @(Get-DependencyAlerts $Config); if ($a.Count -eq $script:last) { $script:same++ } else { $script:same = 0 }; $script:last = $a.Count
        if ($script:same -ge 2 -and $a.Count -ge $AtLeast -and $a.Count -lt $Below) { , $a }
    }
}
function Invoke-Node { param([string[]] $NodeArgs) $o = Invoke-Native { & node @NodeArgs }; if ($LASTEXITCODE -ne 0) { throw "node failed: $($o -join ' ')" }; return $o }
function Get-Answer {
    # GitHub's own words out of an error: {"message":"...\n\nRequired status check \"x\" is failing."}
    param([string] $Text, [string] $Org) $Text = $Text.Replace($Org, '<test-org>')
    if ($Text -match '"message"\s*:\s*("(?:[^"\\]|\\.)*")') { return ((ConvertFrom-Json "[$($Matches[1])]")[0] -replace '\s+', ' ').Trim() }
    return $Text
}
function Send-Change {
    # Push, pull request, wait for the review, try to merge. Returns what happened. The gate decides, not this function.
    param($Config, [string] $Branch, [string[]] $Fixes, [string] $Title, [switch] $Close)
    $b = "$Branch-" + (Get-Date).ToString('MMddHHmmss'); $sha = Push-Fix $Config $b $Fixes $Title; $pr = New-Pull $Config $b $Title
    $review = Wait-Workflow $Config 'dependency-review.yml' $sha 'pull_request'; $null = Wait-Workflow $Config 'tests.yml' $sha 'pull_request'
    $merged = $true; $said = ''; $commit = $null
    try { $commit = Merge-Pull $Config $pr.number } catch { $merged = $false; $said = Get-Answer "$_" $Config.Org }
    if ($Close -and -not $merged) { Close-Pull $Config $pr.number }
    return [ordered]@{ ran = (Get-Date).ToString('o'); pull = $pr.number; title = $Title; run = $review.id; review = $review.conclusion; merged = $merged; commit = $commit; answer = $said }
}
function Set-Gate {
    # Writes the ruleset from security\dependency-gate.json
    param($Config)
    $j = Get-Content (Join-Path $script:LabRoot 'security\dependency-gate.json') -Raw | ConvertFrom-Json
    $old = @(Invoke-GhApi -Path "repos/$($Config.Full)/rulesets" | ForEach-Object { $_ } | Where-Object name -eq $j.name)[0]
    if ($old) { return Invoke-GhApi -Method PUT -Path "repos/$($Config.Full)/rulesets/$($old.id)" -Body $j }
    return Invoke-GhApi -Method POST -Path "repos/$($Config.Full)/rulesets" -Body $j
}
function Get-GateConfig {
    # The rules file as it is on main right now
    param($Config) $f = Invoke-GhApi -Path "repos/$($Config.Full)/contents/.github/dependency-review.yml?ref=main"
    return [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($f.content -replace '\s', '')))
}
