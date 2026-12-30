# T1·20 · shared helpers, dot-sourced by every script in this folder.
# Everything goes through Security & Compliance PowerShell (Connect-IPPSSession).
#
# Three traps these helpers guard against, both documented by Microsoft:
#   1. -WhatIf does nothing in Security & Compliance PowerShell. So Invoke-Change does the dry run itself.
#   2. Get-RetentionCompliancePolicy with a name that doesn't exist returns EVERY policy. So we list, then match the exact name.

#   3. Its cmdlets live in a module, and a module doesn't see our $ErrorActionPreference. Without the next lines a failed
#      change prints red text and the script carries on. Seen live 2026-12-30.
$ErrorActionPreference = 'Stop'
$PSDefaultParameterValues = @{}
foreach ($n in '*-*RetentionCompliance*', '*-ComplianceTag', '*-AdaptiveScope*') { $PSDefaultParameterValues["${n}:ErrorAction"] = 'Stop' }
$script:Names = @{
    OldPolicy       = 'Old Teams cleanup'
    Scope           = 'Client advisers'
    ChatPolicy      = 'Client chats 7 years'
    EmailPolicy     = 'Client email 7 years'
    CopilotPolicy   = 'Copilot chats 7 years'
    ClientLabel     = 'Client record 7 years'
    MarketingLabel  = 'Marketing draft 1 year'
    PublishPolicy   = 'Publish labels'
    AutoMarketing   = 'Auto-label marketing drafts'
    AutoClient      = 'Auto-label client records'
}
$script:TeamsChatApp = 'User:TeamsChatUserInteractions'
$script:CopilotApps  = 'User:M365Copilot,CopilotForSecurity,CopilotinFabricPowerBI,CopilotStudio,CopilotinBusinessApplicationplatformsSales,SQLCopilot'

function Get-LabName { param([Parameter(Mandatory)] [string] $Key) return "$($cfg.Prefix) $($script:Names[$Key])" }

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    # Your real values live in config.local.psd1 (git-ignored, never pushed). Any key in it overrides config.psd1.
    $local = if ($env:T120_CONFIG_LOCAL) { $env:T120_CONFIG_LOCAL } else { Join-Path $PSScriptRoot 'config.local.psd1' }
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    foreach ($k in 'TenantId', 'OperatorUpn', 'PilotMailbox', 'PilotSite', 'ReviewerUpn') {
        if (-not $cfg[$k] -or $cfg[$k] -like 'YOUR-*') { throw "config: set $k in config.local.psd1." }
    }
    # The lab may only ever reach one mailbox and one site.
    if ($cfg.PilotMailbox -notmatch '^[^@\s,]+@[^@\s,]+$') { throw 'config: PilotMailbox must be one email address. Never All.' }
    if ($cfg.PilotSite -notmatch '^https://[^/\s,]+\.sharepoint\.com/sites/[^\s,]+$') { throw 'config: PilotSite must be one site URL (https://.../sites/name). Never All.' }
    if ($cfg.Prefix.Length -lt 4) { throw 'config: Prefix is too short to be safe.' }
    return $cfg
}

function Connect-LabPurview {
    # Roles: Compliance Administrator (or Compliance Data Administrator) covers every step the scripts run.
    param([Parameter(Mandatory)] $Config)
    $open = { @(Get-ConnectionInformation | Where-Object { $_.State -eq 'Connected' -and $_.IsEopSession }) }
    if (-not (& $open).Count) {
        # EnableSearchOnlySession is required for retention cmdlets since module 3.9.0.
        Connect-IPPSSession -UserPrincipalName $Config.OperatorUpn -EnableSearchOnlySession -DisableWAM -ShowBanner:$false
    }
    $c = @(& $open)
    if (-not $c.Count -or @($c | Where-Object { $_.UserPrincipalName -ne $Config.OperatorUpn -or "$($_.TenantID)" -ne $Config.TenantId }).Count) {
        throw 'Signed in to a different tenant or account from the one in config. Run Disconnect-ExchangeOnline and try again.'
    }
}

function Invoke-Change {
    # Every write goes through here, so -WhatIf really is a dry run.
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [string] $What, [Parameter(Mandatory)] [scriptblock] $Do)
    if ($PSCmdlet.ShouldProcess($What, 'Change')) { & $Do | Out-Null; Write-Host "  done  $What" }
}

function Get-Exact {
    # Lists, then matches the exact name. Never passes a name that might not exist to a Get- cmdlet.
    param([Parameter(Mandatory)] [ValidateSet('Policy', 'AppPolicy', 'Label', 'Scope')] [string] $Type, [Parameter(Mandatory)] [string] $Name)
    $all = switch ($Type) {
        'Policy'    { Get-RetentionCompliancePolicy -DistributionDetail }
        'AppPolicy' { Get-AppRetentionCompliancePolicy -DistributionDetail }
        'Label'     { Get-ComplianceTag }
        'Scope'     { Get-AdaptiveScope }
    }
    return @($all) | Where-Object { $_ -and $_.Name -eq $Name } | Select-Object -First 1
}

function Get-PolicyRule {
    # The rule of a policy we have just read, so the name is known to exist.
    param([Parameter(Mandatory)] $Policy, [switch] $App)
    if ($App) { return @(Get-AppRetentionComplianceRule -Policy $Policy.Name) | Select-Object -First 1 }
    return @(Get-RetentionComplianceRule -Policy $Policy.Name) | Select-Object -First 1
}

function ConvertTo-Days {
    param($Duration)
    if ("$Duration" -eq 'Unlimited') { return [double]::PositiveInfinity }
    $n = 0.0
    if (-not [double]::TryParse("$Duration", [ref] $n)) { return $null }
    return $n
}

function Test-InList {
    # Is this mailbox or site in a location list? Reads names, addresses and plain strings.
    param($List, [Parameter(Mandatory)] [string] $Target)
    foreach ($i in @($List)) {
        if (-not $i) { continue }
        foreach ($v in "$i", $i.Name, $i.DisplayName, $i.PrimarySmtpAddress) { if ($v -and "$v" -eq $Target) { return $true } }
    }
    return $false
}

function Get-ScopeState {
    # Yes / No / Unknown. A new scope can take up to five days to fill, so "no members yet" is Unknown, not No.
    param([Parameter(Mandatory)] [string] $ScopeName, [Parameter(Mandatory)] [string] $Target)
    if (-not (Get-Exact -Type Scope -Name $ScopeName)) { return 'Unknown' }
    # A brand-new scope answers with a server error instead of an empty list. Seen live 2026-12-30.
    try { $rows = @(Get-AdaptiveScopeMembers -Identity $ScopeName) }
    catch { Write-Host "  note  can't read the members of '$ScopeName' yet: $($_.Exception.Message)"; return 'Unknown' }
    if ($rows.Count -le 1) { return 'Unknown' }          # the first row is only metadata
    $hit = $rows | Select-Object -Skip 1 | Where-Object { ($_ | ConvertTo-Json -Depth 4 -Compress) -like "*$Target*" }
    if (-not $hit) { return 'No' }
    if (@($hit | Where-Object { "$($_.State)" -ne 'Removed' }).Count) { return 'Yes' } else { return 'No' }
}

function Get-RetentionSetting {
    # Every retention POLICY in the tenant that covers one place, for the pilot. Reads all policies, not just the lab's:
    # the one nobody remembers is the one you need to see.
    param([Parameter(Mandatory)] [ValidateSet('Teams chat', 'Email', 'Copilot', 'Site')] [string] $Place, [Parameter(Mandatory)] $Config)
    $target = if ($Place -eq 'Site') { $Config.PilotSite } else { $Config.PilotMailbox }
    $rows = @(@(Get-RetentionCompliancePolicy -DistributionDetail) | Where-Object { $_ } | ForEach-Object { [pscustomobject]@{ P = $_; App = $false } }) +
            @(@(Get-AppRetentionCompliancePolicy -DistributionDetail) | Where-Object { $_ } | ForEach-Object { [pscustomobject]@{ P = $_; App = $true } })
    foreach ($r in $rows) {
        $p = $r.P; $apps = @($p.Applications) -join ','
        $covers = switch ($Place) {
            'Teams chat' { [bool] @($p.TeamsChatLocation | Where-Object { $_ }).Count -or $apps -match 'TeamsChatUserInteractions' }
            'Copilot'    { $apps -match 'M365Copilot' }
            'Email'      { (-not $r.App) -and ($apps -match 'User:Exchange' -or (-not $apps -and @($p.ExchangeLocation | Where-Object { $_ }).Count)) }
            'Site'       { (-not $r.App) -and ([bool] @($p.SharePointLocation | Where-Object { $_ }).Count -or $apps -match 'SharePoint') }
        }
        if (-not $covers) { continue }
        $rule = Get-PolicyRule -Policy $p -App:$r.App
        if (-not $rule -or $rule.ApplyComplianceTag -or $rule.PublishComplianceTag) { continue }   # label policies carry no setting of their own
        $list = if ($Place -eq 'Site') { $p.SharePointLocation } elseif ($Place -eq 'Teams chat' -and @($p.TeamsChatLocation | Where-Object { $_ }).Count) { $p.TeamsChatLocation } else { $p.ExchangeLocation }
        $not  = if ($Place -eq 'Site') { $p.SharePointLocationException } elseif ($Place -eq 'Teams chat' -and @($p.TeamsChatLocation | Where-Object { $_ }).Count) { $p.TeamsChatLocationException } else { $p.ExchangeLocationException }
        $scoped = $true
        $scopes = @($p.AdaptiveScopeLocation | Where-Object { $_ })
        if ($scopes.Count) {
            $states = @(foreach ($s in $scopes) { $n = if ($s.Name) { $s.Name } else { "$s" }; Get-ScopeState -ScopeName $n -Target $target })
            $applies = if ($states -contains 'Yes') { 'Yes' } elseif ($states -contains 'Unknown') { 'Unknown' } else { 'No' }
        }
        elseif (-not @($list | Where-Object { $_ }).Count) { $applies = 'Unknown' }     # no scope and no list came back: not the same as "covers nobody"
        elseif (Test-InList $list 'All') { $scoped = $false; $applies = if (Test-InList $not $target) { 'No' } else { 'Yes' } }
        else { $applies = if (Test-InList $list $target) { 'Yes' } else { 'No' } }
        [pscustomobject]@{
            Name = $p.Name; Kind = 'Policy'; Scoped = $scoped; Enabled = [bool] $p.Enabled; Applies = $applies
            Action = "$($rule.RetentionComplianceAction)"; Days = ConvertTo-Days $rule.RetentionDuration
        }
    }
}

function Resolve-Retention {
    <# The principles of retention, for one item. Assumes every setting starts its clock on the same day.
       1 Keeping beats deleting.  2 The longest keep wins.
       3 A label's delete beats any policy's, and a scoped policy's delete beats an org-wide one's.  4 The shortest delete wins.
       Keep and delete are worked out separately. Doesn't model eDiscovery holds or priority cleanup. #>
    param([object[]] $Setting = @())
    $Setting = @($Setting | Where-Object { $_ })
    if (@($Setting | Where-Object { $null -eq $_.Days -or $_.Action -notin 'Keep', 'Delete', 'KeepAndDelete' }).Count) { throw 'A setting has an action or a period this script cannot read. Look at it in the portal.' }
    if (@($Setting | Where-Object Kind -eq 'Label').Count -gt 1) { throw 'An item can only carry one retention label.' }
    $keep = $Setting | Where-Object { $_.Action -in 'Keep', 'KeepAndDelete' } | Sort-Object Days -Descending | Select-Object -First 1
    $del  = @($Setting | Where-Object { $_.Action -in 'Delete', 'KeepAndDelete' })
    $why = 'nothing deletes it'
    if (@($del | Where-Object Kind -eq 'Label').Count) { $del = @($del | Where-Object Kind -eq 'Label'); $why = "the label's delete beats every policy" }
    elseif (@($del | Where-Object Scoped).Count) { $del = @($del | Where-Object Scoped); $why = 'scoped policies beat org-wide ones, then the shortest delete wins' }
    elseif ($del.Count) { $why = 'the shortest delete wins' }
    $d = $del | Sort-Object Days | Select-Object -First 1
    $keepDays = if ($keep) { $keep.Days } else { 0 }
    $gone = if ($d) { [math]::Max($d.Days, $keepDays) } else { [double]::PositiveInfinity }
    if ($d -and $keepDays -gt $d.Days) { $why = "keeping beats deleting: '$($keep.Name)' holds it past '$($d.Name)'" }
    [pscustomobject]@{
        KeptForDays = $keepDays; KeptBy = $(if ($keep) { $keep.Name } else { '-' })
        DeletedAfterDays = $gone; DeletedBy = $(if ($d) { $d.Name } else { '-' }); Why = $why
    }
}
