<#
.SYNOPSIS
    T2·19 Step 6 · one word in responder/plan.json: review becomes autonomous.  -Phase Open | Restore
    Open restarts this lab's seat service, and the held seats are lost. Run it while release 2 is live and the load is running.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Open', 'Restore')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab -Latch:$IUnderstandThisIsNotATestOrg; $repo = "repos/$($cfg.Full)"
if (-not $PSCmdlet.ShouldProcess($cfg.Full, "$Phase, and start the responder")) { return }
Write-Step '6' $Phase
$to = if ($Phase -eq 'Open') { 'autonomous' } else { 'review' }
$f = Invoke-GhApi -Path "$repo/contents/responder/plan.json"; $t = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($f.content)); $n = $t -replace '"mode": "\w+"', "`"mode`": `"$to`""
if ($n -ne $t) { $null = Invoke-GhApi -Method PUT -Path "$repo/contents/responder/plan.json" -Body @{ message = "Responder mode: $to"; sha = $f.sha; branch = 'main'; content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($n)) } }
Write-Ok "one word on main: mode = $to"
if ($Phase -eq 'Restore') { foreach ($s in 'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'B1', 'B2', 'B3', 'B4', 'B5', 'B6') { $null = Invoke-RestMethod -Method Post "$($cfg.Shop)/hold?seat=$s" -TimeoutSec 60 } }
$held = Get-Held $cfg; $p = Get-P95 $cfg
$run = Start-Flow $cfg 'responder.yml'; $says = Get-Marks $cfg $run 'RESPONDER'; $says | ForEach-Object { Write-Host "  $_" }
if ($run.conclusion -ne 'success') { throw "the responder ended with '$($run.conclusion)'" }
$x = @(Invoke-GhApi -Path "$repo/issues?labels=incident&state=open" | ForEach-Object { $_ })[0]; $keep = (Read-State $cfg 'respond.json').issue
if ($x -and $x.number -ne $keep) { $null = Invoke-GhApi -Method PATCH -Path "$repo/issues/$($x.number)" -Body @{ state = 'closed'; state_reason = 'not_planned' } }
Write-Note 'four minutes of new numbers'
Start-Sleep -Seconds 240
$h2 = Get-Held $cfg; $p2 = Get-P95 $cfg '2m'
Write-Host "  held seats   before $held · after $h2"; Write-Host "  p95          before $($p.p95) ms · after $($p2.p95) ms"
Save-State $cfg "break-it-$Phase.json" @{ says = $says; heldBefore = $held; heldAfter = $h2; p95Before = $p.p95; p95After = $p2.p95; issue = $x.number }
