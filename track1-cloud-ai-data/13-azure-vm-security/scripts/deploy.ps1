# T1·13 · builds the lab. Needs: Owner on the test subscription. -WhatIf previews and changes nothing.
[CmdletBinding(SupportsShouldProcess)] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg

# Step 0 · encryption at host is a per-subscription feature registration (free).
$state = Invoke-Az @('feature', 'show', '--namespace', 'Microsoft.Compute', '--name', 'EncryptionAtHost', '--query', 'properties.state', '-o', 'tsv')
if ($state -ne 'Registered' -and $PSCmdlet.ShouldProcess('subscription', 'register EncryptionAtHost')) {
    Invoke-Az @('feature', 'register', '--namespace', 'Microsoft.Compute', '--name', 'EncryptionAtHost') | Out-Null
    do { Start-Sleep 30; $state = Invoke-Az @('feature', 'show', '--namespace', 'Microsoft.Compute', '--name', 'EncryptionAtHost', '--query', 'properties.state', '-o', 'tsv'); "  feature: $state" } while ($state -ne 'Registered')
    Invoke-Az @('provider', 'register', '-n', 'Microsoft.Compute') | Out-Null
}
foreach ($ns in 'Microsoft.DataProtection', 'Microsoft.RecoveryServices', 'Microsoft.GuestConfiguration', 'Microsoft.Security') {
    if ($PSCmdlet.ShouldProcess($ns, 'register resource provider')) { Invoke-Az @('provider', 'register', '-n', $ns, '--wait') | Out-Null }
}

# Step 6 (paid, off by default) · Defender for Servers Plan 2, needed for just-in-time access.
if ($cfg.EnableJit -and $PSCmdlet.ShouldProcess('subscription', 'turn on Defender for Servers Plan 2 (PAID)')) {
    $before = Get-AzJson @('security', 'pricing', 'show', '-n', 'VirtualMachines')
    $file = Join-Path $script:StateDir 'defender-before.json'
    if (-not (Test-Path $file)) { @{ tier = $before.pricingTier; subPlan = $before.subPlan } | ConvertTo-Json | Set-Content $file -Encoding utf8 }
    Invoke-Az @('security', 'pricing', 'create', '-n', 'VirtualMachines', '--tier', 'Standard', '--subplan', 'P2') | Out-Null
}

# Steps 1 to 6 · the Azure resources. The VM password is random and not kept:
# reset it with 'az vm user update' when you want to sign in.
$bytes = New-Object byte[] 24; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$paramFile = Join-Path $script:StateDir 'deploy.parameters.json'
$params = @{ location = $cfg.Location; workRg = $cfg.WorkRg; guardRg = $cfg.GuardRg; vmSize = $cfg.VmSize
    adminUsername = $cfg.AdminUsername; adminPassword = ('Aa1!' + [Convert]::ToBase64String($bytes)); enableJit = [bool]$cfg.EnableJit }
$body = @{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = @{} }
foreach ($k in $params.Keys) { $body.parameters[$k] = @{ value = $params[$k] } }
$template = Join-Path $script:LabRoot 'bicep\main.bicep'
try {
    $body | ConvertTo-Json -Depth 5 | Set-Content $paramFile -Encoding utf8 -WhatIf:$false
    $common = @('--location', $cfg.Location, '--template-file', $template, '--parameters', "@$paramFile")
    if ($WhatIfPreference) { Invoke-Az (@('deployment', 'sub', 'what-if') + $common); return }
    Invoke-Az (@('deployment', 'sub', 'create', '-n', 't113') + $common + @('-o', 'none')) | Out-Null
}
finally { if (Test-Path $paramFile) { Remove-Item $paramFile -Force -WhatIf:$false } }

$vault = (Get-LabVault $cfg).name
# Step 4 · back up the server (trusted launch needs the Enhanced policy) and take the first recovery point.
$vmId = Invoke-Az @('vm', 'show', '-g', $cfg.WorkRg, '-n', 'vm-t113-files', '--query', 'id', '-o', 'tsv')
Invoke-Az @('backup', 'protection', 'enable-for-vm', '-g', $cfg.WorkRg, '-v', $vault, '--vm', $vmId, '--policy-name', 'EnhancedPolicy') | Out-Null
$keep = (Get-Date).ToUniversalTime().AddDays(7).ToString('dd-MM-yyyy')
$job = Get-AzJson (@('backup', 'protection', 'backup-now', '--retain-until', $keep) + (Get-ItemArgs $cfg $vault))
"Backup job started: $($job.name). The first recovery point can take an hour; verify.ps1 shows it."

# Step 5 · multi-user authorization: destructive vault changes now also need rights on the Resource Guard.
Invoke-Az @('backup', 'vault', 'resource-guard-mapping', 'update', '-g', $cfg.WorkRg, '-n', $vault, '--resource-guard-id', (Get-GuardId $cfg)) | Out-Null
'Deployed. Next: verify.ps1'
