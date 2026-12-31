# T1·14 · shared helpers. Azure calls go through the Azure CLI; kubectl runs inside Azure (az aks command invoke),
# so a private cluster needs no VPN and no local kubectl.
$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'   # run-time outputs (git-ignored)

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    foreach ($k in 'TenantId', 'SubscriptionId', 'AllowedCallerCidr') {
        if ($cfg[$k] -like 'YOUR-*') { throw "config: set $k in scripts/config.local.psd1." }
    }
    if ($cfg.PolicyEffect -notin 'Deny', 'Audit', 'Disabled') { throw "PolicyEffect must be Deny, Audit or Disabled." }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

function Invoke-Az {
    # Runs az and stops on failure. Arguments are passed through as given.
    $out = & az @args --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw "az $($args[0..1] -join ' ') failed. See the output above." }
    return $out
}

function Set-LabSubscription {
    param([Parameter(Mandatory)] $Config)
    Invoke-Az account set --subscription $Config.SubscriptionId | Out-Null
    $tenant = Invoke-Az account show --query tenantId -o tsv
    if ($tenant -ne $Config.TenantId) { throw 'The CLI is signed in to a different tenant from the one in config. Stopped.' }
}

function Get-LabOutputs {
    $f = Join-Path $script:StateDir 'outputs.json'
    if (-not (Test-Path $f)) { throw 'No state/outputs.json. Run deploy.ps1 first.' }
    return Get-Content $f -Raw | ConvertFrom-Json
}

function Expand-Manifest {
    # Copies a k8s/ template into state/, filling in {{NAME}} values.
    param([Parameter(Mandatory)] [string] $Name, [hashtable] $Values = @{})
    $text = Get-Content (Join-Path $script:LabRoot "k8s/$Name") -Raw
    foreach ($k in $Values.Keys) { $text = $text.Replace("{{$k}}", "$($Values[$k])") }
    if ($text -match '\{\{\w+\}\}') { throw "$Name still has an unfilled value: $($Matches[0])" }
    $out = Join-Path $script:StateDir $Name
    [IO.File]::WriteAllText($out, ($text -replace "`r", ''))
    return $out
}

function Invoke-Kube {
    # Runs one command line inside the private cluster. Returns @{ Code; Log }.
    param([Parameter(Mandatory)] $Config, [Parameter(Mandatory)] [string] $Command, [string] $File)
    $a = @('aks', 'command', 'invoke', '-g', $Config.ResourceGroup, '-n', (Get-LabOutputs).clusterName, '--command', $Command)
    if ($File) { $a += @('--file', $File) }
    $r = (Invoke-Az @a -o json | Out-String | ConvertFrom-Json)
    return [pscustomobject]@{ Code = $r.exitCode; Log = "$($r.logs)".Trim() }
}
