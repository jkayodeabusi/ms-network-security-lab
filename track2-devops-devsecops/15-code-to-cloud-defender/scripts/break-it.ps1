<#
.SYNOPSIS
    T2·15 Step 7 · one repo falls out of the connection. Its alert doesn't disappear. Its reason to be first does.
.DESCRIPTION
    Open    : takes the exposed repo off the list of what we may look at (state\connected.json), and ranks again.
    Restore : puts everything back.
    Nothing changes in Azure or on GitHub. In real life this happens when the connector covers some organizations only (guide G2).
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidateSet('Open', 'Restore')] [string] $Phase)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
foreach ($f in 'alerts.json', 'running.json') { if (-not (Test-Path (Join-Path $cfg.StateDir $f))) { throw 'Run map.ps1 first.' } }
$list = $(if ($Phase -eq 'Open') { @($cfg.Repos | Where-Object { $_ -ne $cfg.Exposed }) } else { @('*') }); $c = Join-Path $cfg.StateDir 'connected.json'
if (-not $PSCmdlet.ShouldProcess($c, "connected: $($list -join ', ')")) { return }
Write-Step '7' "Connected: $($list -join ', ')"
ConvertTo-Json -InputObject @($list) -Compress | Set-Content $c -Encoding ASCII
Invoke-Tool 'rank.mjs' @((Join-Path $cfg.StateDir 'alerts.json'), (Join-Path $cfg.StateDir 'running.json'), $c) | ForEach-Object { Write-Host $_ }
