<# Sends the made-up 03:10 intrusion: a sign-in from abroad and mass file renames. No real activity happens.
   -Devices picks which stand-ins the rename signal names. #>
[CmdletBinding()]
param([ValidateSet('ward','mri')][string[]]$Devices = @('ward', 'mri'))
. "$PSScriptRoot\common.ps1"
$o = Get-LabOutputs
$name, $suffix = $o.upn -split '@'
$now = (Get-Date).ToUniversalTime().ToString('o')
$rows = @()
foreach ($d in $Devices) {
    $rows += @{ TimeGenerated = $now; Signal = 'mass_rename'; HostName = "vm-t126-$d"; Detail = '400 files renamed in 60 s (made up)' }
}
$rows += @{ TimeGenerated = $now; Signal = 'signin_abroad'; AccountName = $name; UpnSuffix = $suffix; Detail = 'Sign-in from an unfamiliar country (made up)' }
Invoke-Rest post "$($o.endpoint)/dataCollectionRules/$($o.dcr)/streams/Custom-Response_CL?api-version=2023-01-01" $rows 'https://monitor.azure.com' | Out-Null
$now | Set-Content (Join-Path $StateDir 'sent.txt')
"Sent $($rows.Count) signals at $now. An incident each, usually within 5 to 15 minutes."
