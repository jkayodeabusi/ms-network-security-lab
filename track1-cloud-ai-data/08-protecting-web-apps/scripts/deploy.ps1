<#
.SYNOPSIS
    T1·08 · Protecting Public Web Apps on Azure with Front Door WAF and DDoS Protection.
.DESCRIPTION
    Builds Steps 2 to 7 of guide/click-through.md and approves the Front Door private endpoint.
    COST: Front Door Premium bills its monthly base fee by the hour. Run teardown.ps1 the same day.
    Needs: Azure CLI with Bicep. Contributor on a resource group in a TEST subscription.
.EXAMPLE
    .\deploy.ps1 -WhatIf
    .\deploy.ps1
    .\deploy.ps1 -OriginOnly     # the break-it: redeploy only the shop's lock-down (Steps 3 and 5)
    .\deploy.ps1 -Enforce        # Step 4: the gateway WAF moves from Detection to Prevention
#>
[CmdletBinding()]
param([switch] $WhatIf, [switch] $OriginOnly, [switch] $Enforce)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Invoke-Az account set --subscription $cfg.SubscriptionId | Out-Null
$bicep = Join-Path $script:LabRoot 'bicep'
$flag = { param($v) "$v".ToLower() }

if ($OriginOnly) {
    Write-Step '3+5' 'the origin lock-down only'
    $o = Get-LabOutputs
    $fdid = (Invoke-Az resource show -g $cfg.ResourceGroup -n "$($cfg.Prefix)-afd" --resource-type Microsoft.Cdn/profiles).properties.frontDoorId
    $p = @("prefix=$($cfg.Prefix)", "location=$($cfg.Location)", "suffix=$($o.shopAppName.Split('-')[-1])", "frontDoorId=$fdid",
           "lockOrigin=$(& $flag $cfg.LockOrigin)", "originRules=$(& $flag $cfg.OriginRules)")
    if ($WhatIf) { az deployment group what-if -g $cfg.ResourceGroup -f (Join-Path $bicep 'modules\origins.bicep') -p @p; return }
    Invoke-Az deployment group create -g $cfg.ResourceGroup -n t108-origins -f (Join-Path $bicep 'modules\origins.bicep') -p @p | Out-Null
    Write-Host "  lockOrigin=$($cfg.LockOrigin) originRules=$($cfg.OriginRules)"
    return
}

$values = @{
    prefix = $cfg.Prefix; location = $cfg.Location; lockOrigin = [bool]$cfg.LockOrigin; originRules = [bool]$cfg.OriginRules
    allowedCountries = @($cfg.AllowedCountries); loginPerMinute = [int]$cfg.LoginPerMinute
    enablePortal = [bool]$cfg.EnablePortal; enableApi = [bool]$cfg.EnableApi; enableDdosIp = [bool]$cfg.EnableDdosIp
    gatewayWafMode = $(if ($Enforce) { 'Prevention' } else { 'Detection' })
}
if ($cfg.EnableApi) {
    $keyFile = Join-Path $script:StateDir 'jwt-key.txt'
    if (-not (Test-Path $keyFile)) {
        $bytes = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
        Set-Content -Path $keyFile -Value ([Convert]::ToBase64String($bytes)) -Encoding Ascii
    }
    $values.publisherEmail = $cfg.PublisherEmail
    $values.jwtKey = (Get-Content $keyFile -Raw).Trim()
}
if ($cfg.EnablePortal) {
    # A self-signed certificate made in memory. A real portal uses a certificate from Key Vault.
    $rsa = New-Object Security.Cryptography.RSACng -ArgumentList 2048
    $req = New-Object Security.Cryptography.X509Certificates.CertificateRequest -ArgumentList 'CN=partner-portal.t108.example', $rsa,
        ([Security.Cryptography.HashAlgorithmName]::SHA256), ([Security.Cryptography.RSASignaturePadding]::Pkcs1)
    $cert = $req.CreateSelfSigned([DateTimeOffset]::UtcNow.AddMinutes(-5), [DateTimeOffset]::UtcNow.AddDays(30))
    $password = [Guid]::NewGuid().ToString('N')
    $values.certPfxBase64 = [Convert]::ToBase64String($cert.Export('Pfx', $password))
    $values.certPassword = $password
}

# Secrets go in a parameter file under state/ (git-ignored), which is deleted straight after.
$params = @{}; foreach ($k in $values.Keys) { $params[$k] = @{ value = $values[$k] } }
$paramFile = Join-Path $script:StateDir 'deploy.parameters.json'
@{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = $params } |
    ConvertTo-Json -Depth 8 | Set-Content -Path $paramFile -Encoding UTF8

try {
    if ($WhatIf) {
        az deployment group what-if -g $cfg.ResourceGroup -f (Join-Path $bicep 'main.bicep') -p "@$paramFile"
        return
    }
    Write-Step 2 'Front Door Premium, WAF, private origin and the shop (and any extras you turned on)'
    Invoke-Az group create --name $cfg.ResourceGroup --location $cfg.Location --tags lab=t108 | Out-Null
    $dep = Invoke-Az deployment group create -g $cfg.ResourceGroup -n t108 -f (Join-Path $bicep 'main.bicep') -p "@$paramFile"
}
finally { Remove-Item $paramFile -ErrorAction SilentlyContinue }

$out = [ordered]@{}
foreach ($p in $dep.properties.outputs.PSObject.Properties) { $out[$p.Name] = $p.Value.value }
$out | ConvertTo-Json | Set-Content -Path (Join-Path $script:StateDir 'outputs.json') -Encoding UTF8

Write-Step 3 'approve the private endpoint that Front Door asked for'
$approved = $false
foreach ($try in 1..30) {
    $conns = @(Invoke-Az network private-endpoint-connection list --id $out.shopAppId)
    foreach ($c in $conns) {
        $state = $c.properties.privateLinkServiceConnectionState
        # Only the request with our own message is approved.
        if ($state.status -eq 'Pending' -and $state.description -eq "$($cfg.Prefix) front door") {
            Invoke-Az network private-endpoint-connection approve --id $c.id --description "$($cfg.Prefix) front door" | Out-Null
            $approved = $true
        }
        elseif ($state.status -eq 'Approved') { $approved = $true }
    }
    if ($approved) { break }
    Start-Sleep -Seconds 20
}
if (-not $approved) { Write-Warning 'No pending private endpoint request yet. Run deploy.ps1 again, or approve it in the portal (guide Step 3).' }
else { Write-Host '  approved' }

Write-Host "`nShop (through Front Door): $($out.shopUrl)"
Write-Host 'Front Door needs a few minutes to spread new settings to its edge locations. Then run verify.ps1.'
