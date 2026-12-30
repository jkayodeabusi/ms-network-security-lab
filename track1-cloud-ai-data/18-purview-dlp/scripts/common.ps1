# T1·18 · shared helpers, dot-sourced by every script in this folder.
# Roles: Compliance Administrator (Purview) and Exchange Administrator (Step 6). No Graph scopes.
$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'                       # run-time outputs (git-ignored)
$script:CopilotLocation = '470f2276-e011-4e9d-a6ec-20768be3a4b0'           # Microsoft's fixed ID for the Copilot location

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    # Your real values live in config.local.psd1 (git-ignored, never pushed). Any key in it overrides config.psd1.
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    foreach ($k in 'TenantDomain', 'OperatorUpn', 'PilotUser', 'PartnerDomain') {
        if ($cfg[$k] -like 'YOUR-*') { throw "config: set $k in config.local.psd1 (dev or trial tenant only)." }
    }
    if ($cfg.DevicesMode -notin 'Enable', 'TestWithNotifications') { throw 'config: DevicesMode must be Enable or TestWithNotifications.' }
    $cfg.Names = @{
        Files = "$($cfg.Prefix) Mail, files and chat"; Devices = "$($cfg.Prefix) Devices"; Copilot = "$($cfg.Prefix) Copilot prompts"
        RuleMany = "$($cfg.Prefix) Recipe book to outsiders"; RuleFew = "$($cfg.Prefix) One code to outsiders"
        RuleDevices = "$($cfg.Prefix) Formulation leaves the laptop"; RuleCopilot = "$($cfg.Prefix) Formulation in a prompt"
        Template = "$($cfg.Prefix) Partner mail"; MailRule = "$($cfg.Prefix) Encrypt partner mail"
    }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

function Connect-Lab {
    param([Parameter(Mandatory)] $Config)
    if (-not (Get-Command Connect-IPPSSession -ErrorAction SilentlyContinue)) {
        throw 'ExchangeOnlineManagement is missing. See requirements.psd1.'
    }
    # Reuse an open session, so a run of several scripts asks you to sign in once. -DisableWAM signs in through the browser.
    $open = @(Get-ConnectionInformation | Where-Object { $_.State -eq 'Connected' -and $_.UserPrincipalName -eq $Config.OperatorUpn })
    if (-not @($open | Where-Object { -not $_.IsEopSession }).Count) { Connect-ExchangeOnline -UserPrincipalName $Config.OperatorUpn -ShowBanner:$false -DisableWAM }
    # Guard: stop if this is not the tenant in config.
    if (@(Get-AcceptedDomain | ForEach-Object { "$($_.DomainName)" }) -notcontains $Config.TenantDomain) {
        Disconnect-ExchangeOnline -Confirm:$false; throw 'Signed in to a different tenant from the one in config. Stopped.'
    }
    if (-not @($open | Where-Object { $_.IsEopSession }).Count) { Connect-IPPSSession -UserPrincipalName $Config.OperatorUpn -ShowBanner:$false -DisableWAM }
}

function Get-ByName {
    # The Get- cmdlets throw when a name doesn't exist, so list and filter.
    param([Parameter(Mandatory)] [string] $Command, [Parameter(Mandatory)] [string] $Name)
    return @(& $Command | Where-Object { $_.Name -eq $Name -or "$($_.Identity)" -eq $Name })[0]
}

function ConvertTo-Flat {
    # DLP settings come back as hashtables, objects or JSON text, depending on the cmdlet. Return every object inside, as hashtables.
    param($Value)
    if ($null -eq $Value) { return }
    if ($Value -is [string]) {
        if ($Value.Trim() -match '^[\[{]') { try { ConvertTo-Flat ($Value | ConvertFrom-Json) } catch { return } }
        return
    }
    if ($Value -is [System.Collections.IDictionary]) {
        $h = @{}; foreach ($k in $Value.Keys) { $h["$k"] = $Value[$k] }
        $h; foreach ($k in $h.Keys) { ConvertTo-Flat $h[$k] }
        return
    }
    if ($Value -is [System.Collections.IEnumerable]) { foreach ($v in $Value) { ConvertTo-Flat $v }; return }
    if ($Value -is [pscustomobject]) {
        $h = @{}; foreach ($p in $Value.PSObject.Properties) { $h[$p.Name] = $p.Value }
        $h; foreach ($k in $h.Keys) { ConvertTo-Flat $h[$k] }
    }
}

function Get-SiteGroupId {
    param([Parameter(Mandatory)] $Config)
    if ($Config.SiteGroupId) { return $Config.SiteGroupId }
    foreach ($g in @(ConvertTo-Flat (Get-PolicyConfig).SiteGroups)) {
        if (@($g.Values | Where-Object { $_ -is [string] }) -contains $Config.SiteGroup) {
            foreach ($k in 'Id', 'Guid', 'GroupId', 'Identity') { if ("$($g[$k])" -match '^[0-9a-fA-F-]{36}$') { return "$($g[$k])" } }
        }
    }
    # Microsoft's ready-made group isn't in that list (seen live 2026-12-30). If you added it to the rule in the portal (guide Step 4), reuse its ID.
    $paste = Get-DeviceSetting (Get-ByName Get-DlpComplianceRule $Config.Names.RuleDevices) 'PasteToBrowser'
    if ($paste) { foreach ($g in @(ConvertTo-Flat $paste['pasteSensitiveDomainsGroup'])) { if ($g['id']) { return "$($g['id'])" } } }
    return $null
}

function Get-DeviceSetting {
    # One Endpoint DLP restriction from a rule, by name.
    param($Rule, [string] $Name)
    return @(ConvertTo-Flat $Rule.EndpointDlpRestrictions | Where-Object { $_['Setting'] -eq $Name })[0]
}
