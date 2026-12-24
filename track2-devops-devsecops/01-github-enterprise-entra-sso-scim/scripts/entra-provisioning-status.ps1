<#
.SYNOPSIS
    T2·01 Step 3 · read-only: is Entra's provisioning job to GitHub running, healthy and scoped to assigned users only?
.DESCRIPTION
    Needs: Microsoft.Graph.Authentication, and a sign-in with ONLY Application.Read.All and Synchronization.Read.All
    (delegated). Run it in your dev tenant after guide G3. Writes state/entra-provisioning.json (git-ignored).
#>
#Requires -Modules Microsoft.Graph.Authentication
[CmdletBinding()]
param()

$cfg = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'config.psd1')
$state = Join-Path (Split-Path -Parent $PSScriptRoot) 'state'
if (-not (Test-Path $state)) { New-Item -ItemType Directory -Path $state | Out-Null }
Connect-MgGraph -Scopes 'Application.Read.All', 'Synchronization.Read.All' -NoWelcome

$name = $cfg.EntraAppName.Replace("'", "''")
$sp = @((Invoke-MgGraphRequest -Uri "v1.0/servicePrincipals?`$filter=displayName eq '$name'&`$select=id,displayName,accountEnabled,appRoleAssignmentRequired").value)
if ($sp.Count -ne 1) { throw "Expected one enterprise app named '$($cfg.EntraAppName)', found $($sp.Count). Set EntraAppName in config.psd1." }
$jobs = @((Invoke-MgGraphRequest -Uri "v1.0/servicePrincipals/$($sp[0].id)/synchronization/jobs").value)
if (-not $jobs) { Write-Host 'FAIL  no provisioning job: SSO without SCIM. A leaver keeps their GitHub access.' -ForegroundColor Red; exit 1 }
$job = $jobs[0]; $last = $job.status.lastSuccessfulExecution
$rows = @(
    [pscustomobject]@{ Check = 'sign-in needs assignment'; Value = $sp[0].appRoleAssignmentRequired; Result = $(if ($sp[0].appRoleAssignmentRequired) { 'PASS' } else { 'FAIL' }) }
    [pscustomobject]@{ Check = 'provisioning schedule';    Value = "$($job.schedule.state), every $($job.schedule.interval)"; Result = $(if ($job.schedule.state -eq 'Active') { 'PASS' } else { 'FAIL' }) }
    [pscustomobject]@{ Check = 'provisioning state';       Value = $job.status.code; Result = $(if ($job.status.code -in 'Active', 'InProgress') { 'PASS' } else { 'FAIL' }) }
    [pscustomobject]@{ Check = 'last successful cycle';    Value = $last.timeEnded; Result = $(if ($last.timeEnded) { 'PASS' } else { 'FAIL' }) }
)
$rows | Format-Table -AutoSize | Out-String | Write-Host
$rows | ConvertTo-Json | Set-Content -Path (Join-Path $state 'entra-provisioning.json') -Encoding UTF8
exit $(if (@($rows | Where-Object Result -eq 'FAIL').Count) { 1 } else { 0 })
