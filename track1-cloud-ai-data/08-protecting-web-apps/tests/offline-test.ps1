# T1·08 offline test: no Azure. A copy of the lab runs against a pretend az and curl.exe.
$ErrorActionPreference = 'Stop'
$lab = Split-Path -Parent $PSScriptRoot
$work = Join-Path ([IO.Path]::GetTempPath()) ("t108-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work, "$work\scripts", "$work\state" | Out-Null
Copy-Item "$lab\scripts\*.ps1", "$lab\scripts\config.psd1" "$work\scripts"
Copy-Item "$lab\bicep" $work -Recurse
Set-Content "$work\scripts\config.local.psd1" "@{ SubscriptionId = '00000000-test'; EnableApi = `$true; EnablePortal = `$true; EnableDdosIp = `$true; PublisherEmail = 'lab@example.com' }" -Encoding UTF8

$global:results = @()
function Assert($name, [bool] $ok) {
    $global:results += $ok
    Write-Host ("{0}  {1}" -f $(if ($ok) { 'ok  ' } else { 'FAIL' }), $name)
}

# ── pretend Azure and pretend internet; $global:state says which locks are on
$global:state = @{ Locked = $true; Rules = $true }
$global:calls = @()
function global:az {
    $line = $args -join ' '; $global:calls += $line; $global:LASTEXITCODE = 0
    $r = switch -Regex ($line) {
        '^deployment group create .*main\.bicep' {
            $i = [array]::IndexOf($args, '-p'); $global:paramText = Get-Content ($args[$i + 1].TrimStart('@')) -Raw
            $v = @{ shopUrl = 'https://fd.test'; shopDirectUrl = 'https://app.test'; shopAppName = 't108-shop-abc123'; shopAppId = '/app'
                    apiUrl = 'https://fdapi.test'; apiDirectUrl = 'https://apim.test'; portalUrl = 'https://gw.test'; portalDirectUrl = 'https://portalapp.test' }
            $outs = @{}; foreach ($k in $v.Keys) { $outs[$k] = @{ value = $v[$k] } }
            @{ properties = @{ outputs = $outs } }; break }
        'private-endpoint-connection list' { , @(@{ id = 'c1'; properties = @{ privateLinkServiceConnectionState = @{ status = $global:pe; description = 't108 front door' } } }); break }
        'private-endpoint-connection approve' { $global:pe = 'Approved'; @{}; break }
        'wafweb' { @{ properties = @{ policySettings = @{ mode = 'Prevention' }
                    managedRules = @{ managedRuleSets = @(@{ ruleSetType = 'Microsoft_DefaultRuleSet' }, @{ ruleSetType = 'Microsoft_BotManagerRuleSet' }) }
                    customRules = @{ rules = @(@{ name = 'LimitSignIns'; ruleType = 'RateLimitRule' }) } } }; break }
        'gw-waf' { @{ properties = @{ policySettings = @{ mode = 'Detection' } } }; break }
        'gw-ip' { @{ properties = @{ ddosSettings = @{ protectionMode = 'Enabled' } } }; break }
        '-n t108-afd' { @{ properties = @{ frontDoorId = 'fd-id' } }; break }
        '/app/config/web' {
            if ($global:state.Rules) { @{ properties = @{ ipSecurityRestrictionsDefaultAction = 'Deny'; ipSecurityRestrictions = @(@{ ipAddress = 'AzureFrontDoor.Backend'; headers = @{ 'x-azure-fdid' = @('fd-id') } }) } } }
            else { @{ properties = @{ ipSecurityRestrictionsDefaultAction = 'Allow'; ipSecurityRestrictions = @() } } }; break }
        '^resource show --ids /app' { @{ properties = @{ publicNetworkAccess = $(if ($global:state.Locked) { 'Disabled' } else { 'Enabled' }) } }; break }
        default { @{} }
    }
    ConvertTo-Json -InputObject $r -Depth 10
}
function global:curl.exe {
    $url = $args[-1]; $line = $args -join ' '; $global:LASTEXITCODE = 0
    if ($url -like 'https://app.test*') { if ($global:state.Rules) { return '403' } else { return '200' } }
    if ($url -like 'https://apim.test*' -or $url -like 'https://portalapp.test*') { return '403' }
    if ($url -like 'https://fdapi.test*') { if ($line -match 'Bearer') { return '200' } else { return '401' } }
    if ($url -match '\?q=' -or $line -match 'python-requests') { return '403' }
    return '200'
}
function Run-Verify { $o = & powershell.exe -NoProfile -Command "exit 0" 2>$null; $global:out = & "$work\scripts\verify.ps1" 6>&1 | Out-String }

try {
    $global:pe = 'Pending'
    & "$work\scripts\deploy.ps1" 6>$null
    $p = ($global:paramText | ConvertFrom-Json).parameters
    Assert 'deploy: gateway starts in Detection' ($p.gatewayWafMode.value -eq 'Detection')
    Assert 'deploy: lock-down defaults are on' ($p.lockOrigin.value -and $p.originRules.value)
    $pfx = New-Object Security.Cryptography.X509Certificates.X509Certificate2 -ArgumentList ([Convert]::FromBase64String($p.certPfxBase64.value)), ([string]$p.certPassword.value)
    Assert 'deploy: self-signed PFX opens with its password' ($pfx.HasPrivateKey)
    Assert 'deploy: parameter file with secrets is deleted' (-not (Test-Path "$work\state\deploy.parameters.json"))
    Assert 'deploy: private endpoint approved' ($global:pe -eq 'Approved')

    . "$work\scripts\common.ps1"
    $t = (New-LabToken -Subject 'x').Split('.')
    $key = [Convert]::FromBase64String((Get-Content "$work\state\jwt-key.txt" -Raw).Trim())
    $h = New-Object Security.Cryptography.HMACSHA256 -ArgumentList (, $key)
    Assert 'token: signature checks out' ((ConvertTo-Base64Url $h.ComputeHash([Text.Encoding]::UTF8.GetBytes("$($t[0]).$($t[1])"))) -eq $t[2])

    Run-Verify; Assert 'verify healthy: 0 FAIL' ($global:out -match ' 0 FAIL')
    $global:state.Locked = $false
    Run-Verify; Assert 'break-it stage 1: exactly 1 FAIL (second lock holds)' ($global:out -match ' 1 FAIL' -and $global:out -match 'PASS  Step 3  Going around')
    $global:state.Rules = $false
    Run-Verify; Assert 'break-it stage 2: direct request now gets through' ($global:out -match 'FAIL  Step 3  Going around' -and $global:out -match ' 4 FAIL')

    $global:calls = @(); $global:state.Locked = $true; $global:state.Rules = $true
    & "$work\scripts\deploy.ps1" -OriginOnly 6>$null
    Assert 'deploy -OriginOnly: redeploys only the origins file' ([bool]($global:calls -match 'deployment group create .*origins\.bicep .*suffix=abc123') -and -not ($global:calls -match 'main\.bicep'))
}
finally { Remove-Item $work -Recurse -Force; Remove-Item function:az, function:curl.exe -ErrorAction SilentlyContinue }

# ── the shop's one-line server and the real curl.exe traffic flags, on this machine only
$bicep = Get-Content "$lab\bicep\modules\web-app.bicep" -Raw
$js = [regex]::Match($bicep, "var server = '(.*)'\r?\n").Groups[1].Value
$jsFile = Join-Path ([IO.Path]::GetTempPath()) 't108-server.js'
Set-Content $jsFile $js -Encoding Ascii
$env:PORT = '18108'; $env:SITE_TITLE = 'local test'
$node = Start-Process node -ArgumentList "`"$jsFile`"" -PassThru -WindowStyle Hidden
try {
    Start-Sleep -Seconds 2
    Assert 'server: / gives 200' ((curl.exe -s -o NUL -w '%{http_code}' http://127.0.0.1:18108/) -eq '200')
    $c = @(curl.exe -s -Z --parallel-max 10 -X POST -d 'u=a' -o NUL -w '%{http_code}\n' 'http://127.0.0.1:18108/login?try=[1-30]')
    Assert "curl: 30 parallel sign-ins, all 401 (got $($c.Count))" ($c.Count -eq 30 -and @($c | Where-Object { $_ -ne '401' }).Count -eq 0)
}
finally { Stop-Process -Id $node.Id -Force; Remove-Item $jsFile }

$bad = @($global:results | Where-Object { -not $_ }).Count
Write-Host "`n$($global:results.Count - $bad) passed, $bad failed"
if ($bad) { exit 1 }
