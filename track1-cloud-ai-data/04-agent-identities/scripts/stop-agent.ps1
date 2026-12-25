<#
.SYNOPSIS
    T1·04 · Step 2 · The off switch. Stops one of the lab's agents getting new tokens. -On switches it back on.

.DESCRIPTION
    A token that is already out works until it expires. For a normal app-only token that's about an hour.
    In the portal a sponsor can switch an agent identity off, but only an owner or an admin can switch it back on.

.EXAMPLE
    .\stop-agent.ps1 -Which Old
    .\stop-agent.ps1 -Which New -On
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidateSet('Old', 'New')] [string] $Which, [switch] $On)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg
Write-Step 2 "Switch the $($Which.ToLower()) agent $(if ($On) { 'on' } else { 'off' })"
if ($Which -eq 'Old') { $x = Get-OneByName -Path 'servicePrincipals' -Name $script:OldAppName; $suffix = '' }
else { $x = Get-Agent; $suffix = '/microsoft.graph.agentIdentity' }
if (-not $x) { throw "The $Which agent isn't in the tenant." }
Invoke-Graph -Method PATCH -Path "v1.0/servicePrincipals/$($x.id)$suffix" -What "'$($x.displayName)' -> $(if ($On) { 'on' } else { 'off' })" -Body @{ accountEnabled = [bool]$On } | Out-Null
if (-not $WhatIfPreference) { Write-Host "  '$($x.displayName)' is $(if ($On) { 'on' } else { 'off. It gets no new tokens' })." }
