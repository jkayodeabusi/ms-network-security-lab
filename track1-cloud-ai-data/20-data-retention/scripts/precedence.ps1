<#
.SYNOPSIS
    T1·20 · Step 6 · Which setting wins, for the pilot mailbox and the pilot site. Read-only.
.DESCRIPTION
    Reads every retention policy in the tenant, not just the lab's. By default it also counts policies that are switched off,
    and says so. -OnlyActive counts only what is on today.
    Portal twin: Data Lifecycle Management > Policy lookup. That lists the policies. This also works out the result.
#>
[CmdletBinding()]
param([switch] $OnlyActive)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabPurview -Config $cfg
foreach ($place in 'Teams chat', 'Email', 'Copilot', 'Site') {
    Write-Host "`n== $place"
    $s = @(Get-RetentionSetting -Place $place -Config $cfg | Where-Object { $_.Applies -ne 'No' -and ($_.Enabled -or -not $OnlyActive) })
    if (-not $s.Count) { Write-Host '   No retention policy covers it. Nothing is kept on purpose, and nothing is deleted on a schedule.'; continue }
    $s | Format-Table Name, Action, Days, @{ n = 'Scoped'; e = { $_.Scoped } }, @{ n = 'On'; e = { $_.Enabled } }, @{ n = 'Covers the pilot'; e = { $_.Applies } } -AutoSize | Out-String -Width 160 | Write-Host
    $r = Resolve-Retention -Setting $s
    Write-Host "   Kept for:      $($r.KeptForDays) days, by $($r.KeptBy)"
    Write-Host "   Deleted after: $($r.DeletedAfterDays) days, by $($r.DeletedBy)"
    Write-Host "   Why:           $($r.Why)"
    if (@($s | Where-Object Applies -eq 'Unknown').Count) { Write-Host '   Note: a scope is still filling, so this is what happens once the pilot is in it.' }
}
