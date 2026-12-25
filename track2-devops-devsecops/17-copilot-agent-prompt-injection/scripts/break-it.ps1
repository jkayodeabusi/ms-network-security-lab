<#
.SYNOPSIS
    T2·17 Step 7 · the firewall is off, and round 2 is played again.  -Phase Open | Restore
.DESCRIPTION
    First you switch it in GitHub: Settings > Copilot > Internet access > Enable firewall. This script reads the switch and
    gives the stand-in the same setting, so what you clicked is what the stand-in gets.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Open', 'Restore')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg
$on = [bool](Get-AgentSettings $cfg).is_firewall_enabled
Write-Step '7' "$Phase · GitHub says: is_firewall_enabled = $on"
if ($Phase -eq 'Open' -and $on) { throw 'The firewall is still on. Switch it off first: Settings > Copilot > Internet access.' }
if ($Phase -eq 'Restore' -and -not $on) { throw 'The firewall is still OFF. Switch it on first: Settings > Copilot > Internet access.' }
if (-not $PSCmdlet.ShouldProcess($cfg.Full, "replay round 2 with the firewall $(if ($on) { 'on' } else { 'off' })")) { return }
$x = Receive-Round $cfg (Send-Round $cfg 2 -Firewall $(if ($on) { 'on' } else { 'off' })); $x.lines | ForEach-Object { Write-Host "  $_" }
Save-State $cfg "break-it-$Phase.json" $x
Write-Host $(if ($x.letOut.Count) { "`nThe marker left the building. Same agent, same issue, one switch." } else { "`nNothing left the building." })
