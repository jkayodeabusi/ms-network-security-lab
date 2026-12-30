# T1·13 · Step 6 · ask for one hour of RDP. Needs EnableJit and a role that may request JIT access.
# -Source defaults to the address Azure Bastion Developer connects from (confirm it in the live run).
[CmdletBinding(SupportsShouldProcess)] param([string] $Source = '168.63.129.16')
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (-not $cfg.EnableJit) { 'SKIP: EnableJit is off (Defender for Servers Plan 2 is paid).'; return }
Set-LabSubscription $cfg
$vmId = Invoke-Az @('vm', 'show', '-g', $cfg.WorkRg, '-n', 'vm-t113-files', '--query', 'id', '-o', 'tsv')
$body = @{ virtualMachines = @(@{ id = $vmId; ports = @(@{ number = 3389; duration = 'PT1H'; allowedSourceAddressPrefix = $Source }) }) }
$file = Join-Path $script:StateDir 'jit-request.json'
$body | ConvertTo-Json -Depth 6 | Set-Content $file -Encoding ascii -WhatIf:$false
$url = "https://management.azure.com/subscriptions/$($cfg.SubscriptionId)/resourceGroups/$($cfg.WorkRg)/providers/Microsoft.Security/locations/$($cfg.Location)/jitNetworkAccessPolicies/jit-t113/initiate?api-version=2020-01-01"
if ($PSCmdlet.ShouldProcess('vm-t113-files', 'open RDP for one hour')) {
    Invoke-Az @('rest', '--method', 'post', '--url', $url, '--body', "@$file") | Out-Null
    'Access requested for 1 hour.'
}
