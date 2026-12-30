<#
.SYNOPSIS
    T1·19 · The Purview and Exchange Online half: role groups, audit check, DLP, audit retention.
.DESCRIPTION
    You don't run this yourself. deploy.ps1, verify.ps1 and teardown.ps1 start it in its own process (common.ps1, Invoke-PurviewPart says why).
    Roles: Compliance Administrator, or Global Administrator of the dev tenant.
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidateSet('Deploy', 'Read', 'Remove')] [string] $Do, [switch] $Enforce)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabCompliance -Config $cfg

if ($Do -eq 'Deploy') {
    Write-Step 1 'Who may look'
    foreach ($rg in 'Insider Risk Management', 'eDiscovery Manager') {
        $g = Get-LabRoleGroup $rg
        if (Test-RoleMember -RoleGroup $g -Upn $cfg.OperatorUpn) { Write-Host "  already in: $rg" }
        elseif ($PSCmdlet.ShouldProcess($rg, 'add OperatorUpn')) {
            Add-RoleGroupMember -Identity $g.Name -Member $cfg.OperatorUpn
            "$rg" | Add-Content -Path (Join-Path $script:StateDir 'roles-added.txt') -Encoding UTF8     # so teardown removes only what we added
        }
    }
    if (-not (Get-LabAdminAuditLogConfig).UnifiedAuditLogIngestionEnabled) { Write-Warning 'Auditing is OFF. Insider Risk reads the audit log, so nothing will be found. Turn it on first (guide, Step 1).' }

    Write-Step 5 'Adaptive Protection: DLP'
    $name = Get-LabName $script:DlpName
    $mode = if ($Enforce) { 'Enable' } else { 'TestWithoutNotifications' }
    if (-not (Get-DlpCompliancePolicy | Where-Object { $_.Name -eq $name })) {
        if ($PSCmdlet.ShouldProcess($name, "new DLP policy ($mode)")) { New-DlpCompliancePolicy -Name $name -ExchangeLocation All -TeamsLocation All -Mode $mode | Out-Null }
    } elseif ($Enforce -and $PSCmdlet.ShouldProcess($name, 'set to Enable')) { Set-DlpCompliancePolicy -Identity $name -Mode Enable }
    $rules = @(
        @{ Name = "$name - elevated"; SharedByIRMUserRisk = @($script:RiskLevel.Elevated); BlockAccess = $true; BlockAccessScope = 'All' }   # 'PerUser' is refused unless users may override the block
        @{ Name = "$name - moderate and minor"; SharedByIRMUserRisk = @($script:RiskLevel.Moderate, $script:RiskLevel.Minor) }
    )
    foreach ($r in $rules) {
        if (Get-DlpComplianceRule | Where-Object { $_.Name -eq $r.Name }) { continue }
        if ($PSCmdlet.ShouldProcess($r.Name, 'new DLP rule')) { New-DlpComplianceRule -Policy $name -AccessScope NotInOrganization -ReportSeverityLevel Low @r | Out-Null }
    }

    Write-Step 6 'Keep the records'
    $name = Get-LabName $script:AuditName
    if (-not (Get-UnifiedAuditLogRetentionPolicy | Where-Object { $_.Name -eq $name })) {
        if ($PSCmdlet.ShouldProcess($name, "keep $($cfg.AuditRecordTypes -join ', ') for $($cfg.AuditDuration)")) {
            New-UnifiedAuditLogRetentionPolicy -Name $name -Description 'T1-19 lab' -RecordTypes $cfg.AuditRecordTypes -RetentionDuration $cfg.AuditDuration -Priority $cfg.AuditPriority | Out-Null
        }
    }
}

if ($Do -eq 'Read') {
    $name = Get-LabName $script:DlpName
    $p = Get-DlpCompliancePolicy | Where-Object { $_.Name -eq $name } | Select-Object -First 1
    $hit = @(Get-DlpComplianceRule | Where-Object { $_.Name -eq "$name - elevated" -and "$($_.SharedByIRMUserRisk)" -match $script:RiskLevel.Elevated -and $_.BlockAccess })
    $a = Get-UnifiedAuditLogRetentionPolicy | Where-Object { $_.Name -eq (Get-LabName $script:AuditName) } | Select-Object -First 1
    [pscustomobject]@{
        AuditOn           = [bool](Get-LabAdminAuditLogConfig).UnifiedAuditLogIngestionEnabled
        Roles             = @('Insider Risk Management', 'eDiscovery Manager' | Where-Object { Test-RoleMember -RoleGroup (Get-LabRoleGroup $_) -Upn $cfg.OperatorUpn })
        DlpMode           = "$($p.Mode)"
        DlpElevatedBlocks = ($hit.Count -eq 1)
        KeepFor           = "$($a.RetentionDuration)"
        KeepTypes         = @($a.RecordTypes | Where-Object { $_ } | ForEach-Object { "$_" })
    } | ConvertTo-Json -Depth 4 | Set-Content $script:PurviewFile -Encoding UTF8
}

if ($Do -eq 'Remove') {
    $n = Get-LabName $script:DlpName
    if ((Get-DlpCompliancePolicy | Where-Object { $_.Name -eq $n }) -and $PSCmdlet.ShouldProcess($n, 'delete')) { Remove-DlpCompliancePolicy -Identity $n -Confirm:$false }
    $n = Get-LabName $script:AuditName
    if ((Get-UnifiedAuditLogRetentionPolicy | Where-Object { $_.Name -eq $n }) -and $PSCmdlet.ShouldProcess($n, 'delete')) { Remove-UnifiedAuditLogRetentionPolicy -Identity $n -Confirm:$false }
    # 4 · Only the role groups this lab added you to
    $added = Join-Path $script:StateDir 'roles-added.txt'
    if (Test-Path $added) {
        foreach ($rg in @(Get-Content $added | Sort-Object -Unique)) { if ($PSCmdlet.ShouldProcess($rg, 'remove OperatorUpn')) { Remove-RoleGroupMember -Identity (Get-LabRoleGroup $rg).Name -Member $cfg.OperatorUpn -Confirm:$false } }
        if ($PSCmdlet.ShouldProcess('state/roles-added.txt', 'delete')) { Remove-Item $added -Confirm:$false }
    }
}
exit 0
