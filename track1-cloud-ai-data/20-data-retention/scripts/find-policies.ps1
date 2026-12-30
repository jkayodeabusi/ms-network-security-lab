<#
.SYNOPSIS
    T1·20 · Lists every retention policy in the tenant, and flags the two kinds that cause trouble. Read-only.
.DESCRIPTION
    DELETES ONLY      removes content and keeps nothing
    TEAMS + COPILOT   the old combined location. From 15 January 2027 Microsoft treats it as Teams only, so Copilot loses its cover
#>
[CmdletBinding()] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabPurview -Config $cfg
$rows = foreach ($app in $false, $true) {
    $list = if ($app) { Get-AppRetentionCompliancePolicy -DistributionDetail } else { Get-RetentionCompliancePolicy -DistributionDetail }
    foreach ($p in @($list | Where-Object { $_ })) {
        $r = Get-PolicyRule -Policy $p -App:$app
        $isLabel = $r -and ($r.ApplyComplianceTag -or $r.PublishComplianceTag)
        $flag = @()
        if (-not $isLabel -and $r -and "$($r.RetentionComplianceAction)" -eq 'Delete') { $flag += 'DELETES ONLY' }
        if (-not $app -and @($p.TeamsChatLocation | Where-Object { $_ }).Count -and (@($p.Applications) -join ',') -notmatch 'TeamsChatUserInteractions') { $flag += 'TEAMS + COPILOT' }
        [pscustomobject]@{ Name = $p.Name; On = $p.Enabled; Type = $(if ($isLabel) { 'label policy' } else { 'retention policy' })
            Action = $(if (-not $isLabel -and $r) { "$($r.RetentionComplianceAction)" }); Days = $(if (-not $isLabel -and $r) { "$($r.RetentionDuration)" }); Flag = $flag -join ', ' }
    }
}
if ($rows) { $rows | Sort-Object Flag -Descending | Format-Table -AutoSize | Out-String -Width 200 | Write-Host } else { Write-Host 'No retention policies in this tenant.' }
