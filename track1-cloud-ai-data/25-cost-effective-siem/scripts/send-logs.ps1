<# Makes harmless made-up events: CEF firewall lines and Syslog on the forwarder, two device events
   through the Logs Ingestion API. All addresses are documentation or private ranges. #>
[CmdletBinding()]
param([int]$Allowed = 20)
. "$PSScriptRoot\common.ps1"
$o = Get-LabOutputs
$shell = @"
for i in `$(seq 1 $Allowed); do
  logger -p local4.info -t CEF "0|Northgate|EdgeFW|1.0|100|Traffic allowed|3|src=10.20.1.15 spt=`$((40000+i)) dst=203.0.113.9 dpt=443 act=allow"
done
logger -p local4.warning -t CEF "0|Northgate|EdgeFW|1.0|900|Large outbound transfer|8|src=10.20.4.77 dst=198.51.100.23 dpt=443 act=allow"
logger -p auth.warning -t sshd "Failed password for invalid user test from 10.20.9.9"
"@
$file = Join-Path $StateDir 'send.sh'
[IO.File]::WriteAllText($file, ($shell -replace "`r", ''))
Invoke-Az vm run-command invoke -g $Config.ResourceGroup -n $o.linuxVm --command-id RunShellScript --scripts "@$file" -o none

$now = (Get-Date).ToUniversalTime().ToString('o')
$body = Join-Path $StateDir 'devices.json'
ConvertTo-Json @(
    @{ TimeGenerated = $now; DeviceId = 'pump-014'; Ward = 'Cardiology'; Event = 'firmware check' }
    @{ TimeGenerated = $now; DeviceId = 'mri-002'; Ward = 'Imaging'; Event = 'new outbound session' }
) | Set-Content $body -Encoding ascii
Invoke-Az rest --method post --resource https://monitor.azure.com `
    --url "$($o.customEndpoint)/dataCollectionRules/$($o.customDcr)/streams/Custom-DeviceGateway_CL?api-version=2023-01-01" `
    --body "@$body" -o none
'Sent. Allow 5 to 20 minutes before the tables fill.'
