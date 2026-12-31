# T1·09 · shared helpers, dot-sourced by every script in this folder. All Azure calls go through the Azure CLI.
$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'    # run-time outputs (git-ignored)
$script:SampleBlob = 'records/patients-sample.csv'
$script:SampleText = "record_id,age_band,postcode_area,condition_code`nMADE-UP-0001,40-49,ZZ1,X00`nMADE-UP-0002,60-69,ZZ2,X11"

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.SubscriptionId -like 'YOUR-*') { throw 'config: set SubscriptionId in config.local.psd1 (a test subscription).' }
    if ($cfg.EnableSearch -and -not $cfg.OperatorIp) { throw 'config: EnableSearch needs OperatorIp (your public IP).' }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    az account set --subscription $cfg.SubscriptionId | Out-Null
    if ($LASTEXITCODE) { throw 'Azure CLI: run az login first.' }
    return $cfg
}

function Write-Step { param($Number, [string] $Title) Write-Host "`n── Step $Number · $Title" -ForegroundColor Cyan }

function Invoke-AzJson {
    # az with JSON output. Returns $null when the resource isn't there.
    $ErrorActionPreference = 'Continue'   # PowerShell 5.1 turns az's stderr into a stop
    $out = az @args --only-show-errors --output json 2>$null
    if ($LASTEXITCODE -or -not $out) { return $null }
    return ($out -join "`n") | ConvertFrom-Json
}

function Get-LabNames {
    # The deployment's own outputs, so no script has to guess a resource name.
    param($Config)
    $o = Invoke-AzJson deployment group show --resource-group $Config.ResourceGroup --name t109 --query properties.outputs
    if (-not $o) { throw 'No deployment called t109 in the resource group. Run deploy.ps1 first.' }
    $n = @{ Storage = $o.storageName.value; Other = $o.otherStorageName.value; Sql = $o.sqlName.value
            Vault = $o.vaultName.value; Search = $o.searchName.value }
    $n.BlobHost  = "$($n.Storage).blob.core.windows.net"
    $n.OtherHost = "$($n.Other).blob.core.windows.net"
    $n.SqlHost   = "$($n.Sql).database.windows.net"
    $n.VaultHost = "$($n.Vault).vault.azure.net"
    return $n
}

function Invoke-OnVm {
    # Runs a bash script inside a lab VM and returns its output. The VMs have no public IP.
    param($Config, [string] $Vm, [string] $Script)
    $file = Join-Path $script:StateDir "$Vm.sh"
    [IO.File]::WriteAllText($file, ($Script -replace "`r", ''))
    $r = Invoke-AzJson vm run-command invoke --resource-group $Config.ResourceGroup --name $Vm --command-id RunShellScript --scripts "@$file"
    if (-not $r) { throw "Run command on $Vm failed." }
    return $r.value[0].message
}

function Get-ProbeResult {
    # What the company's own network sees: the address each name resolves to, and whether the call works.
    param($Config, $Names)
    $sh = @"
for h in $($Names.BlobHost) $($Names.SqlHost) $($Names.VaultHost); do echo "DNS `$h `$(getent ahostsv4 `$h | awk 'NR==1{print `$1}')"; done
T=`$(curl -s -m 10 -H Metadata:true 'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://storage.azure.com/' | python3 -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')
echo "BLOB `$(curl -s -m 15 -o /dev/null -w '%{http_code}' -H "Authorization: Bearer `$T" -H 'x-ms-version: 2023-11-03' https://$($Names.BlobHost)/$script:SampleBlob)"
echo "SQLPORT `$(timeout 8 bash -c '</dev/tcp/$($Names.SqlHost)/1433' 2>/dev/null && echo open || echo closed)"
echo "OTHER `$(curl -s -m 15 -o /dev/null -w '%{http_code}' 'https://$($Names.OtherHost)/records?restype=container&comp=list')"
"@
    $text = Invoke-OnVm -Config $Config -Vm 'vm-t109-probe' -Script $sh
    $r = @{ Raw = $text; Dns = @{}; Blob = ''; SqlPort = ''; Other = '' }
    foreach ($line in $text -split "`n") {
        if ($line -match '^DNS (\S+) (\S+)') { $r.Dns[$Matches[1]] = $Matches[2] }
        elseif ($line -match '^BLOB (\d+)') { $r.Blob = $Matches[1] }
        elseif ($line -match '^SQLPORT (\w+)') { $r.SqlPort = $Matches[1] }
        elseif ($line -match '^OTHER (\d+)') { $r.Other = $Matches[1] }
    }
    return $r
}

function Test-PrivateIp { param([string] $Ip) return $Ip -like '10.20.2.*' }

function Get-HospitalEndpointIp {
    param($Config)
    $nic = Invoke-AzJson network private-endpoint show --resource-group $Config.ResourceGroup --name pe-hospital-score --query 'networkInterfaces[0].id'
    if (-not $nic) { return $null }
    return Invoke-AzJson network nic show --ids $nic --query 'ipConfigurations[0].privateIPAddress'
}

function Get-PublicStatus {
    # The scanner's view: an anonymous GET from wherever you are sitting.
    param([string] $Url)
    try { return [int](Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 20).StatusCode }
    catch { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } else { return 0 } }
}
