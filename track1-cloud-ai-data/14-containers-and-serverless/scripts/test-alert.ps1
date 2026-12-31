<#
.SYNOPSIS
    T1·14 · the AI beat: a harmless stand-in for the miner, inside the model server, so Defender raises a test alert.
.DESCRIPTION
    Copies /bin/echo to a file with Defender's test name and runs it. It prints text and does nothing else.
    Needs Defender for Containers on, with the sensor running. The alert can take up to an hour.
#>
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg
$r = Invoke-Kube $cfg 'bash alert.sh' (Expand-Manifest 'alert.sh')
Write-Host $r.Log
Write-Host "`nSent $((Get-Date).ToUniversalTime().ToString("u")). Look in Defender for Cloud > Security alerts."
