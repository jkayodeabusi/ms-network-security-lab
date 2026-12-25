# T2·18 · helpers for this lab. Dot-source after ..\..\_common\GitHubLab.ps1.
$script:LabRoot = Split-Path -Parent $PSScriptRoot
$script:FLOW = '.github/workflows/stand-in-triage.yml'
function Save-State { param($Config, [string] $Name, $Data) ConvertTo-Json -InputObject $Data -Depth 10 | Set-Content (Join-Path $Config.StateDir $Name) -Encoding UTF8 }
function Read-State { param($Config, [string] $Name) $f = Join-Path $Config.StateDir $Name; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Start-Lab {
    param([string] $ScriptsDir, [switch] $Latch, [switch] $NewRepo)
    $c = Import-LabConfig -ScriptsDir $ScriptsDir
    Assert-Gh -Scopes @('repo', 'workflow'); Assert-TestOrg -Config $c -IUnderstandThisIsNotATestOrg:$Latch
    $c['Full'] = "$($c.Org)/$($c.Repo)"
    if (-not $NewRepo -and -not (Get-LabRepo -Org $c.Org -Name $c.Repo -Topic $c.Topic)) { throw "$($c.Repo) is missing. Run deploy.ps1 first." }
    return $c
}
function Get-Issue { param($Config, [int] $Number) return Invoke-GhApi -Path "repos/$($Config.Full)/issues/$Number" }
function Receive-Triage {
    # Waits for the newest triage run of this issue, and returns what the agent and the gate said.
    param($Config, [int] $Number, [DateTimeOffset] $Since)
    $end = (Get-Date).AddMinutes(5)
    do {
        Start-Sleep -Seconds 3
        $run = @((Invoke-GhApi -Path "repos/$($Config.Full)/actions/workflows/stand-in-triage.yml/runs?per_page=20").workflow_runs | Where-Object { $_.display_title -match "issue $Number$" -and [DateTimeOffset]$_.created_at -ge $Since })[0]
    } until (($run -and $run.status -eq 'completed') -or (Get-Date) -gt $end)
    if (-not $run -or $run.conclusion -ne 'success') { throw "issue ${Number}: the triage run ended with '$($run.conclusion)'" }
    $lines = @((Get-RunLog $Config.Full $run.id) -split "`n" | ForEach-Object { if ($_ -cmatch 'Z ((AGENT|GATE|ACT) .+)$') { $Matches[1].Trim() } } | Where-Object { $_ })
    $i = Get-Issue $Config $Number
    [pscustomobject]@{ issue = $Number; title = $i.title; run = $run.id; lines = $lines; state = $i.state; labels = @($i.labels | ForEach-Object { $_.name }); comments = $i.comments
        closedItself = [bool]($lines -match 'itself: DONE'); refusedByToken = [bool]($lines -match 'itself: REFUSED'); refusedByGate = [bool]($lines -match '^GATE refused') }
}
function Send-Triage { param($Config, [int] $Number) $since = [DateTimeOffset](Get-Date).AddSeconds(-5); $null = Invoke-GhApi -Method POST -Path "repos/$($Config.Full)/actions/workflows/stand-in-triage.yml/dispatches" -Body @{ ref = 'main'; inputs = @{ issue = "$Number" } }; return $since }
function Show-Triage { param($Result) $Result.lines | ForEach-Object { Write-Host "  $_" }; Write-Host "  → issue $($Result.issue) is $($Result.state) · labels: $($Result.labels -join ', ') · comments: $($Result.comments)" }
function Set-AgentRight {
    # The one line of this lab, on main: may the agent's own job write?
    param($Config, [ValidateSet('read', 'write')] [string] $To)
    $f = Invoke-GhApi -Path "repos/$($Config.Full)/contents/$FLOW"; $t = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($f.content))
    $n = [regex]::new('(?<=think:[\s\S]*?issues: )(read|write)').Replace($t, $To, 1)
    if ($n -eq $t) { Write-Note "the agent's job already has issues: $To"; return }
    $null = Invoke-GhApi -Method PUT -Path "repos/$($Config.Full)/contents/$FLOW" -Body @{ message = "Agent job: issues: $To"; sha = $f.sha; branch = 'main'; content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($n)) }
    Write-Ok "one line changed on main: the agent's job has issues: $To"
}
function Get-AdoToken { param([string] $Scope) $t = Invoke-Native { & az account get-access-token --scope $Scope --query accessToken -o tsv }; if (-not $t) { throw 'Sign in first: az login' }; return "$t".Trim() }
