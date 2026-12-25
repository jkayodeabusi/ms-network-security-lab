<#
.SYNOPSIS
    T1·02 · Step 10 · Turn standing Entra role assignments into eligible ones (or remove them), from a CSV.

.DESCRIPTION
    CSV columns: Upn, Role, RoleDefinitionId, Target (Eligible | Remove), EligibleDays.
    A Upn without '@' gets the UpnSuffix from config.psd1.
    - Writes state/bulk-before.json and state/bulk-after.json, so the auditor gets evidence, not a promise.
    - Refuses to touch any break-glass account listed in config.psd1.
    - Run with -WhatIf first. Always.

.EXAMPLE
    .\convert-to-eligible.ps1 -WhatIf
    .\convert-to-eligible.ps1 -CsvPath .\my-tenant.csv
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string] $CsvPath,
    [switch] $SkipConnect      # used when deploy.ps1 calls this script and is already connected
)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (-not $SkipConnect) { Connect-LabGraph -Config $cfg }
if (-not $CsvPath) { $CsvPath = Join-Path $PSScriptRoot $cfg.BulkCsv }
$rows = Import-Csv -Path $CsvPath
$bgUpns = @($cfg.BreakGlassUpns | ForEach-Object { $_.ToLower() })

function Get-Snapshot {
    $snap = @()
    foreach ($row in $rows) {
        $upn = if ($row.Upn -like '*@*') { $row.Upn } else { "$($row.Upn)@$($cfg.UpnSuffix)" }
        $u = Get-UserByUpn -Upn $upn
        if (-not $u) { $snap += [pscustomobject]@{ Upn = $upn; Role = $row.Role; Active = $null; Eligible = $null; Note = 'user not found' }; continue }
        $snap += [pscustomobject]@{
            Upn = $upn; Role = $row.Role
            Active   = @(Get-ActiveRoleAssignments -RoleId $row.RoleDefinitionId -PrincipalId $u.id).Count
            Eligible = @(Get-EligibleRoleSchedules -RoleId $row.RoleDefinitionId -PrincipalId $u.id).Count
            Note = ''
        }
    }
    return $snap
}

$before = Get-Snapshot
$before | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $script:StateDir 'bulk-before.json') -Encoding UTF8
$before | Format-Table -AutoSize | Out-String | Write-Host

foreach ($row in $rows) {
    $upn = if ($row.Upn -like '*@*') { $row.Upn } else { "$($row.Upn)@$($cfg.UpnSuffix)" }
    if ($upn.ToLower() -in $bgUpns) { Write-Warning "Skipping ${upn}: break-glass accounts stay active and permanent."; continue }
    $u = Get-UserByUpn -Upn $upn
    if (-not $u) { Write-Warning "Skipping ${upn}: not found."; continue }
    $active = Get-ActiveRoleAssignments -RoleId $row.RoleDefinitionId -PrincipalId $u.id

    if ($row.Target -eq 'Eligible' -and -not (Get-EligibleRoleSchedules -RoleId $row.RoleDefinitionId -PrincipalId $u.id)) {
        $days = if ($row.EligibleDays) { [int]$row.EligibleDays } else { 90 }
        Invoke-Graph -Method POST -Path 'v1.0/roleManagement/directory/roleEligibilityScheduleRequests' -What "eligible $($row.Role) for $upn ($days days)" -Body @{
            action = 'adminAssign'; justification = 'T1-02 bulk: standing -> eligible'; roleDefinitionId = $row.RoleDefinitionId
            directoryScopeId = '/'; principalId = $u.id
            scheduleInfo = @{ startDateTime = (Get-Date).ToUniversalTime().ToString('o')
                              expiration = @{ type = 'afterDateTime'; endDateTime = (Get-Date).AddDays($days).ToUniversalTime().ToString('o') } }
        } | Out-Null
    }
    if ($active) {
        # Remove the standing assignment through PIM, so it's audited as a PIM request (facts.md L8: confirmed live 2026-12-25).
        Invoke-Graph -Method POST -Path 'v1.0/roleManagement/directory/roleAssignmentScheduleRequests' -What "remove standing $($row.Role) from $upn" -Body @{
            action = 'adminRemove'; justification = 'T1-02 bulk cleanup'; roleDefinitionId = $row.RoleDefinitionId
            directoryScopeId = '/'; principalId = $u.id
        } | Out-Null
    }
}

if (-not $WhatIfPreference) {
    Start-Sleep -Seconds 10   # role changes take a moment to show in reads
    $after = Get-Snapshot
    $after | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $script:StateDir 'bulk-after.json') -Encoding UTF8
    Write-Host 'After:'; $after | Format-Table -AutoSize | Out-String | Write-Host
    Write-Host "Evidence: state/bulk-before.json and state/bulk-after.json"
}
