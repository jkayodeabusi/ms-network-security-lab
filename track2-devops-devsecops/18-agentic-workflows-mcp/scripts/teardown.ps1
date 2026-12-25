<#
.SYNOPSIS
    T2·18 · nothing here costs money. Switches the triage off, so new issues don't start it. The repo and the work item stay.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg
if (-not $PSCmdlet.ShouldProcess($cfg.Full, 'disable the triage workflow')) { return }
$p = "repos/$($cfg.Full)/actions/workflows/stand-in-triage.yml"
if ((Invoke-GhApi -Path $p).state -eq 'active') { $null = Invoke-GhApi -Method PUT -Path "$p/disable" }
Write-Host "  triage workflow: $((Invoke-GhApi -Path $p).state)"
Write-Note 'If you compiled triage.md, disable that one too, and delete the engine secret.'
