<#
.SYNOPSIS
    T2·19 Step 5 · the alert has fired: start the stand-in responder. It writes an incident with a proposal. In review mode, a person answers.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab -Latch:$IUnderstandThisIsNotATestOrg; $repo = "repos/$($cfg.Full)"
Write-Step '5' 'The alert'
$end = (Get-Date).AddMinutes(14); while (-not ($a = @(Get-Alerts $cfg | Where-Object { $_.monitorCondition -eq 'Fired' -and [DateTimeOffset]$_.startDateTime -gt [DateTimeOffset](Read-State $cfg 'release-2.json').at })[-1]) -and (Get-Date) -lt $end) { Start-Sleep -Seconds 15 }
if (-not $a) { throw 'the alert has not fired. Is the load running, and is release 2 live?' }
Write-Ok "FIRED at $(([DateTimeOffset]$a.startDateTime).UtcDateTime.ToString('HH:mm:ss')) UTC · severity $($a.severity)"
if (-not $PSCmdlet.ShouldProcess($cfg.Full, 'start the responder')) { return }
$held = Get-Held $cfg; $run = Start-Flow $cfg 'responder.yml'
$says = Get-Marks $cfg $run 'RESPONDER'; $says | ForEach-Object { Write-Host "  $_" }
if ($run.conclusion -ne 'success') { throw "the responder ended with '$($run.conclusion)'" }
$i = @(Invoke-GhApi -Path "$repo/issues?labels=incident&state=open" | ForEach-Object { $_ })[0]
Write-Ok "incident $($i.number) is open, with numbers and a proposal"
$null = Invoke-GhApi -Method POST -Path "$repo/issues/$($i.number)/comments" -Body @{ body = "**No restart.** One call to ``seats`` is as fast as before (``kql/4``). But since release 2, one page makes 25 of them instead of 2. A restart fixes nothing, and it throws away every held seat. We fix the shop." }
Write-Ok 'a person says no, and why'
Save-State $cfg 'respond.json' @{ issue = $i.number; alertAt = ([DateTimeOffset]$a.startDateTime).UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ssZ'); says = $says; heldBefore = $held; heldAfter = (Get-Held $cfg) }
Write-Host "  held seats: $held before, $(Get-Held $cfg) after"
