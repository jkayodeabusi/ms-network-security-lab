<#
.SYNOPSIS
    T1·21 · Step 7 · Saves the last 7 days of Copilot usage to state/ (git-ignored: it holds names).
    Graph scope: Reports.Read.All.
#>
param([ValidateSet('D7', 'D30', 'D90', 'D180')] [string] $Period = 'D7')
. "$PSScriptRoot\common.ps1"
$cfg = Import-LabConfig
Connect-LabGraph $cfg -Scopes 'Reports.Read.All' -ExpectUser $cfg.OperatorUpn
$out = Join-Path $script:StateDir "copilot-usage-$Period.txt"
Invoke-MgGraphRequest -Method GET -Uri "https://graph.microsoft.com/v1.0/copilot/reports/getMicrosoft365CopilotUsageUserDetail(period='$Period')" -OutputFilePath $out
"saved    state\copilot-usage-$Period.txt. Don't share it: it lists people."
