<#
.SYNOPSIS
    T1·04 · Runs the simulated loan intake agent once, in a container that then goes away. Cents per run.
.EXAMPLE
    .\run-agent.ps1 -Which Old
    .\run-agent.ps1 -Which New
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [ValidateSet('Old', 'New')] [string] $Which)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg
az account set --subscription $cfg.SubscriptionId | Out-Null
$null = Invoke-AgentRun -Which $Which
