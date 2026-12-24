<#
.SYNOPSIS
    T2·02 Step 8 · the force-push that erases the security fix: before the rules, with the rules, and with a quiet bypass.
.DESCRIPTION
    Before : no ruleset. The push succeeds and the fix is gone from main.
    After  : rulesets on. GitHub refuses the same push.
    Bypass : adds "organization admin, always" to the bypass list. The push succeeds again, and the audit shows a bypass.
    Every phase puts main back to the fixed commit and the bypass list back to empty, even if it fails half-way.
    Runs only on the lab repo (topic check). Needs: gh with scope repo; your account must be an org owner for Bypass.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Before', 'After', 'Bypass')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.Repo)"
if (-not (Get-LabRepo -Org $cfg.Org -Name $cfg.Repo -Topic $cfg.Topic)) { throw "$repo not found. Run deploy.ps1 first." }
$rs = @(Invoke-GhApi -Path "repos/$repo/rulesets" | ForEach-Object { $_ })
if ($Phase -eq 'Before' -and $rs) { throw 'Rulesets are already on. Phase Before needs a repo without them.' }
if ($Phase -ne 'Before' -and -not $rs) { throw 'No rulesets yet. Run apply-rulesets.ps1 first.' }
if (-not $PSCmdlet.ShouldProcess("$repo main", "force-push over the security fix (phase $Phase), then restore")) { return }

$good = (Invoke-GhApi -Path "repos/$repo/git/ref/heads/main").object.sha
$branchRules = @($rs | Where-Object { $_.target -eq 'branch' }); $changed = @()
function Set-Bypass($Id, $Actors) {
    $r = Invoke-GhApi -Path "repos/$repo/rulesets/$Id"
    $null = Invoke-GhApi -Method PUT -Path "repos/$repo/rulesets/$Id" -Body @{ name = $r.name; target = $r.target; enforcement = $r.enforcement; conditions = $r.conditions; rules = @($r.rules); bypass_actors = @($Actors) }
}
function Test-FixOnMain {
    $c = Invoke-GhApi -Path "repos/$repo/contents/src/payout.js?ref=main"
    return [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($c.content)).Contains('SECURITY FIX')
}
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('lab-' + [guid]::NewGuid().ToString('N').Substring(0, 8)); $res = $null
try {
    if ($Phase -eq 'Bypass') {
        foreach ($r in $branchRules) { $changed += $r.id; Set-Bypass $r.id @(@{ actor_id = 1; actor_type = 'OrganizationAdmin'; bypass_mode = 'always' }) }
        Write-Warning 'bypass added: organization admin, always'
    }
    Invoke-Native { & git clone --quiet "https://github.com/$repo.git" $tmp } | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'git clone failed. Run: gh auth setup-git' }
    Push-Location $tmp
    try {
        # An old laptop: it never pulled the fix, it adds one harmless commit, and it forces the push
        $fix = (Get-Content (Join-Path $cfg.StateDir 'deploy.json') -Raw | ConvertFrom-Json).fix
        Invoke-Native { & git reset --quiet --hard "$fix~1" } | Out-Null
        Add-Content README.md 'Release notes for Friday'
        Invoke-Native { & git -c user.name='ms-security-lab' -c user.email='lab@users.noreply.github.com' commit --quiet -am 'Release notes' } | Out-Null
        Write-Step '8' "git push --force origin main  (phase $Phase)"
        $out = Invoke-Native { & git push --force origin HEAD:main } | Out-String; $pushed = $LASTEXITCODE -eq 0
        ($out -split "`n" | Where-Object { $_ -match 'remote: -|GH0|rejected|forced update|Bypass' }) | ForEach-Object { Write-Host "  $($_.Trim().Replace($cfg.Org, '<test-org>'))" }
        $fixThere = Test-FixOnMain
        Write-Host "  pushed: $pushed · security fix on main: $fixThere" -ForegroundColor $(if ($fixThere) { 'Green' } else { 'Red' })
        $res = [ordered]@{ phase = $Phase; ran = (Get-Date).ToString('o'); pushed = $pushed; fixOnMainAfter = $fixThere }
        if ($pushed) { Invoke-Native { & git push --quiet --force origin "${good}:refs/heads/main" } | Out-Null }
    } finally { Pop-Location }
} finally {
    foreach ($id in $changed) { Set-Bypass $id @() }
    if ($changed) { Write-Ok 'bypass list is empty again' }
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
$now = (Invoke-GhApi -Path "repos/$repo/git/ref/heads/main").object.sha
if ($now -ne $good) { throw "main is at $now, expected $good. Restore it by hand: git push --force origin ${good}:main" }
Write-Ok "main restored at $($good.Substring(0,7))"
$res | ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir "break-it-$Phase.json") -Encoding UTF8
if ($Phase -eq 'Bypass') { Write-Host 'Now run ./bypass-audit.ps1: the force-push is on record.' }
