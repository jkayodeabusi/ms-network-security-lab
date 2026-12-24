# T2·12 · helpers for this lab. Dot-source after ..\..\_common\GitHubLab.ps1.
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
function Get-OpenAlerts {
    param($Config, [string] $Ref = 'refs/heads/main')
    return @(Invoke-GhApi -Path "repos/$($Config.Full)/code-scanning/alerts?ref=$Ref&state=open&per_page=100" | ForEach-Object { $_ })
}
function Wait-Analysis {
    # GitHub has read the results of JavaScript and of our own checker for this commit.
    param($Config, [string] $Ref, [string] $Sha)
    $null = Wait-For -Minutes 5 -What "scan results for $Ref" -Test {
        $done = @(Invoke-GhApi -Path "repos/$($Config.Full)/code-scanning/analyses?ref=$Ref&per_page=30" | ForEach-Object { $_ } | Where-Object commit_sha -eq $Sha | ForEach-Object category)
        ($done -match 'javascript') -and ($done -contains 'grants')
    }
}
function Invoke-FullScan {
    # A pull request scan can look at the changed lines only. To judge a fix we want the whole branch, so we start the scan ourselves.
    param($Config, [string] $Branch, [string] $Sha)
    $null = Invoke-GhApi -Method POST -Path "repos/$($Config.Full)/actions/workflows/codeql.yml/dispatches" -Body @{ ref = $Branch }
    $null = Wait-Workflow $Config 'codeql.yml' $Sha 'workflow_dispatch'; Wait-Analysis $Config "refs/heads/$Branch" $Sha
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
            foreach ($f in $Fixes) { Copy-Item -Path (Join-Path $script:LabRoot "fixes\$f\*") -Destination $tmp -Recurse -Force }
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
    param($Config, [string] $Branch, [string] $Title, [string] $Body = 'T2·12 lab.')
    return Invoke-GhApi -Method POST -Path "repos/$($Config.Full)/pulls" -Body @{ title = $Title; head = $Branch; base = 'main'; body = $Body }
}
function Merge-Pull {
    # Returns the merge commit, or throws with GitHub's answer.
    param($Config, [int] $Number) return (Invoke-GhApi -Method PUT -Path "repos/$($Config.Full)/pulls/$Number/merge" -Body @{ merge_method = 'squash' }).sha
}
function Close-Pull { param($Config, [int] $Number) $null = Invoke-GhApi -Method PATCH -Path "repos/$($Config.Full)/pulls/$Number" -Body @{ state = 'closed' } }
function Set-Gate {
    # Writes the ruleset from security\code-scanning-gate.json. -SecurityLevel changes the one setting that matters.
    param($Config, [string] $SecurityLevel)
    $j = Get-Content (Join-Path $script:LabRoot 'security\code-scanning-gate.json') -Raw | ConvertFrom-Json
    if ($SecurityLevel) { foreach ($t in @($j.rules | Where-Object type -eq 'code_scanning')[0].parameters.code_scanning_tools) { $t.security_alerts_threshold = $SecurityLevel } }
    $old = @(Invoke-GhApi -Path "repos/$($Config.Full)/rulesets" | ForEach-Object { $_ } | Where-Object name -eq $j.name)[0]
    if ($old) { return Invoke-GhApi -Method PUT -Path "repos/$($Config.Full)/rulesets/$($old.id)" -Body $j }
    return Invoke-GhApi -Method POST -Path "repos/$($Config.Full)/rulesets" -Body $j
}
function Get-GateLevel {
    param($Config)
    $r = @(Invoke-GhApi -Path "repos/$($Config.Full)/rulesets" | ForEach-Object { $_ } | Where-Object name -eq 'code-scanning-gate')[0]; if (-not $r) { return 'no gate' }
    $x = Invoke-GhApi -Path "repos/$($Config.Full)/rulesets/$($r.id)"; if ($x.enforcement -ne 'active') { return $x.enforcement }
    return @(@($x.rules | Where-Object type -eq 'code_scanning')[0].parameters.code_scanning_tools | ForEach-Object security_alerts_threshold | Select-Object -Unique) -join ', '
}
