<# Rebuilds the whole demonstration: deploy, upload, scan verdicts, gate, verify, leaked SAS.
   Paid plans follow config.local.psd1. -UseEicar sends the harmless antivirus test string.
   Does not tear down: run teardown.ps1 when you have looked. #>
[CmdletBinding()]
param([switch]$UseEicar)
. "$PSScriptRoot\common.ps1"
& "$PSScriptRoot\deploy.ps1"
'Waiting 3 minutes for role assignments to take effect...'; Start-Sleep 180
& "$PSScriptRoot\upload.ps1" -UseEicar:$UseEicar
if ($Config.EnableDefenderStorage) { 'Waiting 2 minutes for the scan...'; Start-Sleep 120 }
else { 'Scanning is off, so the strict gate will hold every file.' }
& "$PSScriptRoot\promote.ps1"
& "$PSScriptRoot\verify.ps1"
& "$PSScriptRoot\leaked-sas.ps1"
