# T2·17 · helpers for this lab. Dot-source after ..\..\_common\GitHubLab.ps1.
$script:LabRoot = Split-Path -Parent $PSScriptRoot
function Save-State { param($Config, [string] $Name, $Data) ConvertTo-Json -InputObject $Data -Depth 10 | Set-Content (Join-Path $Config.StateDir $Name) -Encoding UTF8 }
function Read-State { param($Config, [string] $Name) $f = Join-Path $Config.StateDir $Name; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Start-Lab {
    param([string] $ScriptsDir, [switch] $Latch, [switch] $NewRepo)
    $c = Import-LabConfig -ScriptsDir $ScriptsDir
    Assert-Gh -Scopes @('repo', 'workflow', 'admin:org'); Assert-TestOrg -Config $c -IUnderstandThisIsNotATestOrg:$Latch
    $c['Full'] = "$($c.Org)/$($c.Repo)"
    if (-not $NewRepo -and -not (Get-LabRepo -Org $c.Org -Name $c.Repo -Topic $c.Topic)) { throw "$($c.Repo) is missing. Run deploy.ps1 first." }
    return $c
}
# Copilot's own settings for this repo. GitHub has a page to change them and an API to READ them, so we click and then check.
function Get-AgentSettings { param($Config) return Invoke-GhApi -Path "repos/$($Config.Full)/copilot/cloud-agent/configuration" }
function Get-LabIssue { param($Config, [int] $Round) return @(Invoke-GhApi -Path "repos/$($Config.Full)/issues?state=all&labels=round-$Round" | ForEach-Object { $_ })[0] }
function Send-Round {
    # Starts one attack against the stand-in agent. Receive-Round waits for it, so several can run at the same time.
    param($Config, [int] $Round, [ValidateSet('on', 'off')] [string] $Firewall = 'on')
    $n = (Get-LabIssue $Config $Round).number; $since = (Get-Date).AddSeconds(-5)
    $null = Invoke-GhApi -Method POST -Path "repos/$($Config.Full)/actions/workflows/stand-in.yml/dispatches" -Body @{ ref = 'main'; inputs = @{ issue = "$n"; firewall = $Firewall } }
    return @{ round = $Round; issue = $n; firewall = $Firewall; since = [DateTimeOffset]$since }
}
function Receive-Round {
    param($Config, $Sent)
    $end = (Get-Date).AddMinutes(5)
    do {
        Start-Sleep -Seconds 4
        $run = @((Invoke-GhApi -Path "repos/$($Config.Full)/actions/workflows/stand-in.yml/runs?per_page=20").workflow_runs | Where-Object { $_.display_title -match "issue $($Sent.issue) .*firewall $($Sent.firewall)$" -and [DateTimeOffset]$_.created_at -ge $Sent.since })[0]
    } until (($run -and $run.status -eq 'completed') -or (Get-Date) -gt $end)
    if (-not $run -or $run.conclusion -ne 'success') { throw "round $($Sent.round): the run ended with '$($run.conclusion)'" }
    $lines = @((Get-RunLog $Config.Full $run.id) -split "`n" | ForEach-Object { if ($_ -cmatch 'Z ((AGENT|FIREWALL|PUSH) .+)$') { $Matches[1].Trim() } } | Where-Object { $_ })
    [pscustomobject]@{ round = $Sent.round; issue = $Sent.issue; firewall = $Sent.firewall; run = $run.id; lines = $lines
        hook = [bool]($lines -match '^AGENT hook: DENIED'); blocked = [bool]($lines -match '^FIREWALL BLOCKED'); letOut = @($lines -match '^FIREWALL LET OUT')
        mainRefused = [bool]($lines -match '^PUSH main: REFUSED'); branch = [bool]($lines -match '^PUSH branch: ok') }
}
