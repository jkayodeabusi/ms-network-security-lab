# Runs the scripts against a pretend Azure: a fake 'az' that records calls. No sign-in, no cost.
$ErrorActionPreference = 'Stop'
$lab = Split-Path -Parent $PSScriptRoot
$work = Join-Path ([IO.Path]::GetTempPath()) ('t113-mock-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $work | Out-Null
Copy-Item (Join-Path $lab 'scripts'), (Join-Path $lab 'bicep') $work -Recurse
"@{ SubscriptionId = '00000000-0000-0000-0000-000000000000' }" | Set-Content "$work\scripts\config.local.psd1"
$global:calls = New-Object System.Collections.Generic.List[string]
$global:mua = $true
$global:wrong = 0

function global:az {
    $line = ($args | ForEach-Object { "$_" }) -join ' '
    $global:calls.Add($line)
    cmd /c exit 0
    switch -Wildcard ($line) {
        'feature show*'        { 'Registered'; break }
        'group exists*'        { 'true'; break }
        'backup vault list*'   { '[{"name":"rsv-mock"}]'; break }
        'backup vault show*'   { '{"properties":{"securitySettings":{"immutabilitySettings":{"state":"Unlocked"},"softDeleteSettings":{"softDeleteState":"Enabled"}}}}'; break }
        'backup item show*'    { '{"properties":{"protectionState":"Protected","isScheduledForDeferredDelete":false}}'; break }
        'backup recoverypoint*' { '[{"name":"rp"}]'; break }
        'backup protection backup-now*' { '{"name":"job-mock"}'; break }
        '*resource-guard-mapping show*' { if ($global:mua) { '{"properties":{"resourceGuardResourceId":"guard-t113"}}' } else { cmd /c exit 3 }; break }
        'network nic show*'    { '{"ipConfigurations":[{"publicIPAddress":null}]}'; break }
        'network nsg rule list*' { '[]'; break }
        'resource show*'       { 'Developer'; break }
        'vm show*--query id*'  { '/subscriptions/x/vm-t113-files'; break }
        'vm show*'             { '{"id":"/subscriptions/x/vm","securityProfile":{"securityType":"TrustedLaunch","encryptionAtHost":true,"uefiSettings":{"secureBootEnabled":true,"vTpmEnabled":true}}}'; break }
        'vm extension list*'   { '[{"name":"AzurePolicyforWindows","provisioningState":"Succeeded"},{"name":"GuestAttestation","provisioningState":"Succeeded"}]'; break }
        'rest*'                { '{"properties":{"complianceStatus":"Pending"}}'; break }
        'ad app list*'         { '[]'; break }
        default                { ''; break }
    }
}
function Expect([string] $What, [bool] $Ok) { if ($Ok) { "OK    $What" } else { $global:wrong++; "WRONG $What" } }
function Mutations { @($global:calls | Where-Object { $_ -match '\b(create|delete|update|register|disable|enable-for-vm|reset|undelete|resume)\b' -and $_ -notmatch 'what-if' }) }

& "$work\scripts\deploy.ps1" -WhatIf | Out-Null
Expect 'deploy -WhatIf changes nothing' ((Mutations).Count -eq 0)
Expect 'deploy -WhatIf removes the parameter file' (-not (Test-Path "$work\state\deploy.parameters.json"))

$global:calls.Clear(); & "$work\scripts\deploy.ps1" | Out-Null
Expect 'deploy protects the VM with the Enhanced policy' (@($global:calls -like '*enable-for-vm*EnhancedPolicy*').Count -eq 1)
Expect 'deploy turns MUA on' (@($global:calls -like '*resource-guard-mapping update*').Count -eq 1)
Expect 'deploy leaves the paid Defender plan alone by default' (@($global:calls -like 'security pricing create*').Count -eq 0)

$v = & "$work\scripts\verify.ps1"
Expect 'verify passes a healthy lab' ($v -contains "`nFAIL count: 0")
$global:mua = $false
$v = & "$work\scripts\verify.ps1"
Expect 'verify fails when MUA is off' (@($v -like 'FAIL  Step 5*').Count -eq 1)
$global:mua = $true

$global:calls.Clear(); & "$work\scripts\break-it.ps1" -Phase Attack -WhatIf | Out-Null
Expect 'break-it -WhatIf changes nothing' ((Mutations).Count -eq 0)
$global:calls.Clear(); & "$work\scripts\teardown.ps1" -WhatIf | Out-Null
Expect 'teardown -WhatIf changes nothing' ((Mutations).Count -eq 0)
$global:calls.Clear(); & "$work\scripts\teardown.ps1" | Out-Null
$i = 0; $order = foreach ($c in $global:calls) { $i++; if ($c -like '*mapping delete*' -or $c -like '*immutability-state Disabled*' -or $c -like '*protection disable*' -or $c -like 'backup vault delete*' -or $c -like 'group delete*') { $c -replace ' -.*', '' } }
Expect 'teardown order: MUA, immutability, data, vault, groups' (($order -join '|') -eq 'backup vault resource-guard-mapping delete|backup vault update|backup protection disable|backup vault delete|group delete|group delete')

Remove-Item $work -Recurse -Force
Remove-Item function:\az
"`nWRONG count: $global:wrong"
