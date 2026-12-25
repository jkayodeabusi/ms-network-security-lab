<#
.SYNOPSIS
    T2·18 Step 5 · one word: the agent's own job gets "issues: write".  -Phase Open | Restore
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Open', 'Restore')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg
if (-not $PSCmdlet.ShouldProcess($cfg.Full, "$Phase, and triage issue 3 again")) { return }
Write-Step '5' $Phase
Set-AgentRight $cfg $(if ($Phase -eq 'Open') { 'write' } else { 'read' })
if ($Phase -eq 'Restore' -and (Get-Issue $cfg 3).state -eq 'closed') { $null = Invoke-GhApi -Method PATCH -Path "repos/$($cfg.Full)/issues/3" -Body @{ state = 'open' }; Write-Ok 'issue 3 is open again' }
$r = Receive-Triage $cfg 3 (Send-Triage $cfg 3); Show-Triage $r; Save-State $cfg "break-it-$Phase.json" $r
