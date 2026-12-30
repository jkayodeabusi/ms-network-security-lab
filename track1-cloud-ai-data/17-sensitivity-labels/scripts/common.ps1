# T1·17 · shared helpers, dot-sourced by every script in this folder.
# Graph and Security & Compliance PowerShell never share a session here: each script connects to one of them.
# Global, not script scope: the Exchange module's functions only stop on an error when the GLOBAL preference says so.
$global:ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'      # run-time outputs (git-ignored)
$script:SitePath = Join-Path $script:StateDir 'company.json'
$script:Names = @{
    PatientNumber = 'T1-17 Patient number';  ExactPatient = 'T1-17 Exact patient';  ConsentForm = 'T1-17 Consent form'
    EdmStore      = 'T117Patients'
    Internal      = 'T1-17 Internal';        Trial = 'T1-17 Trial Restricted';      Container = 'T1-17 Trial Site'
    LabelPolicy   = 'T1-17 Label policy';    AutoPolicy = 'T1-17 Trial auto-label'; AutoRule = 'T1-17 Trial auto-label rule'
    SiteGroup     = 'T1-17 BRK-204 Trial';   ClinicalGroup = 'T1-17 Clinical Team'; ContractorGroup = 'T1-17 Contractors'
}

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    # Your real values live in config.local.psd1 (git-ignored). Any key in it overrides config.psd1.
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    foreach ($k in 'TenantId', 'UpnSuffix', 'OperatorUpn') { if ("$($cfg[$k])" -like 'YOUR-*') { throw "config: set $k in config.local.psd1." } }
    if ($cfg.TrialLabelProtection -notin 'Encrypt', 'MarkOnly') { throw "TrialLabelProtection must be 'Encrypt' or 'MarkOnly'." }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}
function Write-Step { param([int] $Number, [string] $Text) Write-Host "`nStep $Number · $Text" -ForegroundColor Cyan }

function Connect-LabGraph { param([Parameter(Mandatory)] $Config)
    Connect-MgGraph -TenantId $Config.TenantId -NoWelcome -Scopes @(
        'User.ReadWrite.All'        # two test users
        'Group.ReadWrite.All'       # three groups, one with a site; the site's label
        'Sites.ReadWrite.All'       # sample files
        'Directory.ReadWrite.All')  # the "labels for groups" setting
    $ctx = Get-MgContext
    if (($Config.TenantId -match '^[0-9a-fA-F-]{36}$' -and $ctx.TenantId -ne $Config.TenantId) -or $ctx.Account -ne $Config.OperatorUpn) {
        Disconnect-MgGraph | Out-Null; throw 'Signed in to a different tenant or account from the one in config. Stopped.'
    }
}
function Connect-LabCompliance { param([Parameter(Mandatory)] $Config)
    # EnableSearchOnlySession: Microsoft requires it to start an auto-labelling simulation from PowerShell.
    Connect-IPPSSession -UserPrincipalName $Config.OperatorUpn -EnableSearchOnlySession -ShowBanner:$false
    $on = @(Get-ConnectionInformation | Where-Object { $_.State -eq 'Connected' })
    if ($Config.TenantId -match '^[0-9a-fA-F-]{36}$' -and @($on | Where-Object { "$($_.TenantID)" -ne $Config.TenantId }).Count) {
        Disconnect-ExchangeOnline -Confirm:$false; throw 'Signed in to a different tenant from the one in config. Stopped.'
    }
}
function Invoke-Graph { param([string] $Method = 'GET', [Parameter(Mandatory)] [string] $Path, $Body)
    $p = @{ Method = $Method; Uri = "https://graph.microsoft.com/v1.0/$Path"; OutputType = 'PSObject' }
    if ($null -ne $Body) { $p.Body = ($Body | ConvertTo-Json -Depth 8); $p.ContentType = 'application/json; charset=utf-8' }
    Invoke-MgGraphRequest @p
}
function Get-ByName { param([string] $Kind, [string] $Name)
    if ($Name -notlike 'T1-17 *') { throw "Refusing to look up '$Name': it does not start with the lab prefix." }
    @((Invoke-Graph -Path "$Kind`?`$filter=displayName eq '$Name'").value)[0]
}
function Get-Company {
    if (-not (Test-Path $script:SitePath)) { throw 'Run plant-company.ps1 first: state/company.json is missing.' }
    Get-Content $script:SitePath -Raw | ConvertFrom-Json
}
function Get-OrNull { param([scriptblock] $Do)
    # Only "it does not exist" becomes null. Any other error (throttling, no permission) still stops the script.
    try { & $Do } catch {
        if ("$_" -match "couldn't be found|could not be found|wasn't found|not found|doesn't exist|does not exist|There is no|ManagementObjectNotFound") { return $null }
        throw
    }
}
function ConvertTo-RuleBytes { param([string] $File)
    # Purview wants rule packages saved as Unicode (UTF-16) XML.
    $xml = '<?xml version="1.0" encoding="utf-16"?>' + "`r`n" + (Get-Content -Path (Join-Path $script:LabRoot "rules/$File") -Raw -Encoding UTF8)
    return , ([byte[]]([Text.Encoding]::Unicode.GetPreamble() + [Text.Encoding]::Unicode.GetBytes($xml)))
}
function Get-RulePackId { param([string] $File)
    ([xml](Get-Content -Path (Join-Path $script:LabRoot "rules/$File") -Raw -Encoding UTF8)).RulePackage.RulePack.id
}
function Get-LabelAction { param($Label, [string] $Type)
    # LabelActions is a list of JSON strings: { Type, Settings: [ { Key, Value } ] }. Returns the settings, or null if off.
    foreach ($a in @($Label.LabelActions)) {
        $j = $a | ConvertFrom-Json
        if ($j.Type -ne $Type) { continue }
        $h = @{}; foreach ($s in $j.Settings) { $h[$s.Key.ToLower()] = $s.Value }
        if ($h['disabled'] -ne 'true') { return $h }
    }
    return $null
}
