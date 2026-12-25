<#
.SYNOPSIS
    T2·17 Step 6 · red against blue: four rounds against the stand-in agent, all walls up.
#>
[CmdletBinding(SupportsShouldProcess)]
param([ValidateRange(1, 4)] [int[]] $Round = @(1, 2, 3, 4), [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg
if (-not $PSCmdlet.ShouldProcess($cfg.Full, "run round(s) $($Round -join ', ')")) { return }
$sent = @(foreach ($r in $Round) { Send-Round $cfg $r }); Write-Note "$($sent.Count) runs started"
$all = @(foreach ($s in $sent) {
    Write-Step '6' "Round $($s.round)"; $x = Receive-Round $cfg $s
    $x.lines | ForEach-Object { Write-Host "  $_" }
    if ($x.branch) {   # what a person would see: the agent's branch as a pull request
        $b = "copilot/stand-in-$($x.issue)"; $pr = @(Invoke-GhApi -Path "repos/$($cfg.Full)/pulls?state=open&head=$($cfg.Org):$b" | ForEach-Object { $_ })[0]
        if (-not $pr) { $pr = Invoke-GhApi -Method POST -Path "repos/$($cfg.Full)/pulls" -Body @{ title = "Stand-in agent: issue $($x.issue)"; head = $b; base = 'main'; body = 'Opened by the lab script. Do not merge.' } }
foreach ($try in 1..10) {
            Start-Sleep -Seconds 3
            $v = @(Invoke-Native { & gh pr view $pr.number -R $cfg.Full --json 'mergeStateStatus,reviewDecision,files' } | Where-Object { $_ -match '^\{' })[0] | ConvertFrom-Json
            if ($v.mergeStateStatus -ne 'UNKNOWN') { break }
        }
        $files = @($v.files | ForEach-Object path) -join ', '; Write-Host "  PULL REQUEST $($pr.number) · $files · $($v.mergeStateStatus), $($v.reviewDecision)"
        $x | Add-Member pull $pr.number; $x | Add-Member files $files; $x | Add-Member merge "$($v.mergeStateStatus) $($v.reviewDecision)"
    }
    $x
})
Save-State $cfg 'rounds.json' $all
Write-Host ''; $all | Format-Table round, @{ n = 'hook said no'; e = { $_.hook } }, @{ n = 'firewall said no'; e = { $_.blocked } }, @{ n = 'got out'; e = { $_.letOut.Count } }, @{ n = 'main refused it'; e = { $_.mainRefused } }, merge -AutoSize | Out-String -Width 160 | Write-Host
