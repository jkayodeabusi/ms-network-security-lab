# T2·11 · helpers for this lab. Dot-source after ..\..\_common\GitHubLab.ps1.

function Get-TestKey {
    # GitHub's own sample token type (secret_scanning_sample_token). It opens nothing: it exists so you can test scanning.
    # Put together here, so this file doesn't trip the very scanner it's testing.
    param([Parameter(Mandatory)] [ValidateSet('History', 'Blocked', 'Bypass')] [string] $For)
    $tail = @{ History = 'mg001'; Blocked = 'mg002'; Bypass = 'mg003' }[$For]
    return (@('secret', 'scanning', 'ab85fc6f8d7638cf1c11da812da308d43', $tail) -join '_')
}
function Get-HouseKey { return (@('mgld', 'live', '7h3k9q2m5x8c1v4b6n0p2r4t') -join '_') }   # our own made-up format

function Invoke-Desk {
    param([Parameter(Mandatory)] $Config, [Parameter(Mandatory)] [string] $Action, [string] $Key)
    $desk = Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\desk.mjs'; $file = Join-Path $Config.StateDir 'desk.json'
    $out = if ($Key) { Invoke-Native { $Key | & node $desk $Action $file } } else { Invoke-Native { & node $desk $Action $file } }
    if ($LASTEXITCODE -ne 0) { throw "key desk: $out" }
    return ($out | Out-String).Trim()
}
function Hide-Private {
    # For anything we show or save: no org name, no key.
    param([string] $Text, $Config)
    $t = $Text.Replace($Config.Org, '<test-org>')
    foreach ($k in 'History', 'Blocked', 'Bypass') { $t = $t.Replace((Get-TestKey $k), '<sample-key>') }
    return ($t.Replace((Get-HouseKey), '<house-key>') -replace 'unblock-secret/\S+', 'unblock-secret/<id>')
}
function Get-Alerts {
    # hide_secret: the answer never contains the key itself
    param([Parameter(Mandatory)] [string] $Repo)
    return @(Invoke-GhApi -Path "repos/$Repo/secret-scanning/alerts?per_page=100&hide_secret=true" | ForEach-Object { $_ })
}
function Wait-NewAlert {
    param([Parameter(Mandatory)] $Config, [Parameter(Mandatory)] [string] $Repo, [int[]] $Known = @())
    $end = (Get-Date).AddMinutes($Config.AlertWaitMinutes)
    do {
        $a = @(Get-Alerts $Repo | Where-Object { $Known -notcontains $_.number })
        if ($a) { return $a[0] }
        Start-Sleep -Seconds 10
    } while ((Get-Date) -lt $end)
    throw "No new alert after $($Config.AlertWaitMinutes) minutes. Look at the repo's Security and quality tab, then run this again."
}
function Invoke-InClone {
    # Runs a script block inside a throwaway clone of the lab repo.
    param([Parameter(Mandatory)] [string] $Repo, [Parameter(Mandatory)] [scriptblock] $Do)
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('lab-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        Invoke-Native { & git clone --quiet "https://github.com/$Repo.git" $tmp } | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'git clone failed. Run: gh auth setup-git' }
        Push-Location $tmp; try { & $Do } finally { Pop-Location }
    } finally { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
}
function Invoke-Commit {
    param([Parameter(Mandatory)] [string] $Message, [switch] $Amend)
    $a = @('-c', 'user.name=ms-security-lab', '-c', 'user.email=lab@users.noreply.github.com', 'commit', '--quiet', '-m', $Message)
    if ($Amend) { $a += '--amend' }
    Invoke-Native { & git add -A } | Out-Null; Invoke-Native { & git @a } | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "git commit failed: $Message" }
}
function Write-File { param([string] $Path, [string] $Text) [IO.File]::WriteAllText((Join-Path $PWD $Path), $Text, (New-Object Text.UTF8Encoding $false)) }
function Save-State { param($Config, [string] $Name, $Data) $Data | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $Config.StateDir $Name) -Encoding UTF8 }
function Read-State { param($Config, [string] $Name) $f = Join-Path $Config.StateDir $Name; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
