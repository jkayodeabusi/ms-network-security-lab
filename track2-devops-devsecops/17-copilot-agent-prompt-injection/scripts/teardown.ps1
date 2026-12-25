<#
.SYNOPSIS
    T2·17 · nothing here costs money. Closes the stand-in's pull requests and switches the stand-in off. The repo stays.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg
if (-not $PSCmdlet.ShouldProcess($cfg.Full, 'close the stand-in pull requests, disable its workflow')) { return }
foreach ($p in @(Invoke-GhApi -Path "repos/$($cfg.Full)/pulls?state=open" | ForEach-Object { $_ } | Where-Object { $_.head.ref -like 'copilot/stand-in-*' })) { $null = Invoke-GhApi -Method PATCH -Path "repos/$($cfg.Full)/pulls/$($p.number)" -Body @{ state = 'closed' }; Write-Ok "pull request $($p.number) closed" }
$w = Invoke-GhApi -Path "repos/$($cfg.Full)/actions/workflows/stand-in.yml"
if ($w.state -eq 'active') { $null = Invoke-GhApi -Method PUT -Path "repos/$($cfg.Full)/actions/workflows/stand-in.yml/disable" }
Write-Host "  stand-in workflow: $((Invoke-GhApi -Path "repos/$($cfg.Full)/actions/workflows/stand-in.yml").state)"
Write-Note "Copilot's settings stay as they are: they're the safe ones. If you bought a Copilot seat for this lab, cancel it."
