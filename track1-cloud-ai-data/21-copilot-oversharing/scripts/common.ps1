# T1·21 · shared helpers, dot-sourced by every script in this folder.
# Site scripts need SharePoint Administrator. Graph scripts list their scopes at the top.
$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'      # run-time outputs (git-ignored)

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    $local = Join-Path $PSScriptRoot 'config.local.psd1'  # any key in it overrides config.psd1
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    foreach ($k in 'TenantName', 'TenantId', 'OperatorUpn', 'PilotUser') {
        if ($cfg[$k] -like 'YOUR-*') { throw "config: set $k in config.local.psd1 (dev or trial tenant only)." }
    }
    if ($cfg.SitePath -notlike 't1-21-*') { throw 'config: SitePath must start with t1-21-. The scripts only touch the lab site.' }
    $cfg.AdminUrl = "https://$($cfg.TenantName)-admin.sharepoint.com"
    $cfg.SiteUrl  = "https://$($cfg.TenantName).sharepoint.com/sites/$($cfg.SitePath)"
    $cfg.Everyone = "c:0-.f|rolemanager|spo-grid-all-users/$($cfg.TenantId)"      # "Everyone except external users"
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

function Connect-LabSharePoint {
    param([Parameter(Mandatory)] $Config)
    if (-not (Get-Command Connect-SPOService -ErrorAction SilentlyContinue)) { throw 'The SharePoint Online module is missing. See requirements.psd1.' }
    # The admin URL names the tenant, so this can't land in a different one.
    Connect-SPOService -Url $Config.AdminUrl -UseSystemBrowser $true
}

function Connect-LabGraph {
    param([Parameter(Mandatory)] $Config, [Parameter(Mandatory)] [string[]] $Scopes, [string] $ExpectUser, [switch] $DeviceCode)
    if (-not (Get-Command Connect-MgGraph -ErrorAction SilentlyContinue)) { throw 'Microsoft.Graph.Authentication is missing. See requirements.psd1.' }
    Connect-MgGraph -TenantId $Config.TenantId -Scopes $Scopes -ContextScope Process -NoWelcome -UseDeviceCode:$DeviceCode
    $ctx = Get-MgContext
    if ("$($ctx.TenantId)" -ne $Config.TenantId) { Disconnect-MgGraph | Out-Null; throw 'Signed in to a different tenant from the one in config. Stopped.' }
    if ($ExpectUser -and "$($ctx.Account)" -ne $ExpectUser) { Disconnect-MgGraph | Out-Null; throw 'Signed in as the wrong person for this script. Stopped.' }
}

function Get-LabState { $f = Join-Path $script:StateDir 'lab.json'; if (Test-Path $f) { return (Get-Content $f -Raw | ConvertFrom-Json) }; return [pscustomobject]@{} }
function Set-LabState {
    param([Parameter(Mandatory)] [string] $Name, $Value)
    $s = Get-LabState; $s | Add-Member NoteProperty $Name $Value -Force
    $s | ConvertTo-Json | Set-Content (Join-Path $script:StateDir 'lab.json') -Encoding UTF8 -WhatIf:$false
}

function Get-LabSite { param($Config) return @(Get-SPOSite -Limit All | Where-Object { $_.Url -eq $Config.SiteUrl })[0] }
# SharePoint takes the long claim name when you add an entry, but lists it back without the prefix (seen live 2026-12-30).
function Test-Login { param([string] $Listed, [string] $Claim) return ($Listed -eq $Claim -or $Listed -eq ($Claim -split '\|')[-1]) }
# The site groups an entry is in. Empty = not in any, even if SharePoint still lists the name.
function Get-EntryGroups { param($Config, [string] $Claim) return @(Get-SPOUser -Site $Config.SiteUrl -Limit All | Where-Object { Test-Login $_.LoginName $Claim } | ForEach-Object { $_.Groups } | Where-Object { $_ }) }

function Get-VisitorsGroup {
    # New sites normally come with a Visitors group. If this one didn't, make it.
    param($Config)
    $name = "$($Config.SiteTitle) Visitors"
    if (-not @(Get-SPOSiteGroup -Site $Config.SiteUrl | Where-Object { $_.Title -eq $name }).Count) {
        New-SPOSiteGroup -Site $Config.SiteUrl -Group $name -PermissionLevels 'Read' | Out-Null
    }
    return $name
}
