# T1·13 · reads the settings back and prints PASS, FAIL or SKIP per step. Changes nothing. Needs: Reader.
[CmdletBinding()] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg
$script:fail = 0
function Check([string] $Step, [bool] $Ok, [string] $What) {
    if ($Ok) { "PASS  Step $Step  $What" } else { $script:fail++; "FAIL  Step $Step  $What" }
}
$rg = $cfg.WorkRg
$nic = Get-AzJson @('network', 'nic', 'show', '-g', $rg, '-n', 'nic-vm-t113-files')
Check 1 (-not @($nic.ipConfigurations | Where-Object { $_.publicIPAddress }).Count) 'the server has no public IP address'
$rules = @(Get-AzJson @('network', 'nsg', 'rule', 'list', '-g', $rg, '--nsg-name', 'nsg-t113-servers'))
$open = @($rules | Where-Object { $_.direction -eq 'Inbound' -and $_.access -eq 'Allow' -and $_.sourceAddressPrefix -in '*', 'Internet', '0.0.0.0/0' })
Check 1 ($open.Count -eq 0) 'no inbound rule is open to the internet'
$sku = Invoke-Az @('resource', 'show', '-g', $rg, '-n', 'bas-t113', '--resource-type', 'Microsoft.Network/bastionHosts', '--query', 'sku.name', '-o', 'tsv')
Check 2 ($sku -eq 'Developer') "Bastion SKU is $sku"

$vm = Get-AzJson @('vm', 'show', '-g', $rg, '-n', 'vm-t113-files')
$sp = $vm.securityProfile
Check 3 ($sp.securityType -eq 'TrustedLaunch' -and $sp.uefiSettings.secureBootEnabled -and $sp.uefiSettings.vTpmEnabled) 'trusted launch with secure boot and vTPM'
Check 3 ($sp.encryptionAtHost -eq $true) 'encryption at host is on'
$ext = @(Get-AzJson @('vm', 'extension', 'list', '-g', $rg, '--vm-name', 'vm-t113-files'))
Check 3 (@($ext | Where-Object { $_.name -eq 'GuestAttestation' -and $_.provisioningState -eq 'Succeeded' }).Count -eq 1) 'integrity monitoring extension installed'
$url = "https://management.azure.com$($vm.id)/providers/Microsoft.GuestConfiguration/guestConfigurationAssignments/AzureWindowsBaseline?api-version=2024-04-05"
$r = Invoke-AzRaw @('rest', '--method', 'get', '--url', $url, '-o', 'json')
if ($r.Ok) { "INFO  Step 3  baseline audit result: $((($r.Out | ConvertFrom-Json).properties.complianceStatus))" } else { "FAIL  Step 3  no baseline assignment"; $script:fail++ }

$vault = Get-LabVault $cfg
$full = Get-AzJson @('backup', 'vault', 'show', '-g', $rg, '-n', $vault.name)
$sec = $full.properties.securitySettings
Check 4 ($sec.immutabilitySettings.state -eq 'Unlocked') "immutability is $($sec.immutabilitySettings.state) (production: Locked)"
Check 4 ($sec.softDeleteSettings.softDeleteState -in 'Enabled', 'AlwaysON') "soft delete is $($sec.softDeleteSettings.softDeleteState)"
$item = Invoke-AzRaw (@('backup', 'item', 'show') + (Get-ItemShowArgs $cfg $vault.name) + @('-o', 'json'))
$p = if ($item.Ok) { ($item.Out | ConvertFrom-Json).properties }
Check 4 ($p -and $p.protectionState -in 'Protected', 'IRPending' -and -not $p.isScheduledForDeferredDelete) "backup item state: $($p.protectionState)"
$rp = Invoke-AzRaw (@('backup', 'recoverypoint', 'list') + (Get-ItemArgs $cfg $vault.name) + @('-o', 'json'))
# Counted here: az.cmd on Windows mangles a --query with brackets in it.
$count = if ($rp.Ok -and $rp.Out) { $list = $rp.Out | ConvertFrom-Json; @($list).Count } else { 0 }
if ($count -ge 1) { "PASS  Step 4  recovery points: $count" } else { 'WAIT  Step 4  no recovery point yet (the first backup can take an hour)' }

$map = Invoke-AzRaw @('backup', 'vault', 'resource-guard-mapping', 'show', '-g', $rg, '-n', $vault.name, '-o', 'json')
Check 5 ($map.Ok -and $map.Out -match 'guard-t113') 'multi-user authorization is on'

if (-not $cfg.EnableJit) { 'SKIP  Step 6  just-in-time access (EnableJit is off: paid)' }
else {
    $jit = Invoke-AzRaw @('rest', '--method', 'get', '--url', "https://management.azure.com/subscriptions/$($cfg.SubscriptionId)/resourceGroups/$rg/providers/Microsoft.Security/locations/$($cfg.Location)/jitNetworkAccessPolicies/jit-t113?api-version=2020-01-01")
    Check 6 $jit.Ok 'just-in-time policy covers RDP'
}
"`nFAIL count: $script:fail"
