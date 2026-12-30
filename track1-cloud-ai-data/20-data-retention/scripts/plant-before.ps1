<#
.SYNOPSIS
    T1·20 · Before: makes the old policy nobody remembered. Teams chats, delete after a year, keep nothing.
.DESCRIPTION
    It covers ONE test mailbox and is created switched off. -Enforce switches it on for that mailbox.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Enforce)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabPurview -Config $cfg
$name = Get-LabName OldPolicy
$p = Get-Exact -Type AppPolicy -Name $name
if (-not $p) {
    Invoke-Change "Create policy '$name' (one mailbox, on: $Enforce)" { New-AppRetentionCompliancePolicy -Name $name -Applications $script:TeamsChatApp -ExchangeLocation $cfg.PilotMailbox -Enabled ([bool] $Enforce) }
}
elseif ($Enforce -and -not $p.Enabled) { Invoke-Change "Switch on '$name'" { Set-AppRetentionCompliancePolicy -Identity $name -Enabled $true } }
if (-not $p -or -not (Get-PolicyRule -Policy $p -App)) {
    Invoke-Change "Add its rule: $($cfg.OldPolicy.Action) after $($cfg.OldPolicy.Days) days" {
        New-AppRetentionComplianceRule -Name "$name rule" -Policy $name -RetentionComplianceAction $cfg.OldPolicy.Action -RetentionDuration $cfg.OldPolicy.Days
    }
}
