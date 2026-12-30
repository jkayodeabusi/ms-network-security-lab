<#
.SYNOPSIS
    T1·22 · The Exchange Online half of the lab: mailboxes, groups, and Steps 1 to 3. Called by deploy.ps1, verify.ps1 and teardown.ps1.

.DESCRIPTION
    Runs in its own PowerShell process, because the Graph and Exchange Online modules can't share one.
    Read changes nothing. Every run ends by writing what it found to state/mail.json (git-ignored).
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidateSet('Deploy', 'Read', 'Remove')] [string] $Do, [switch] $Enforce, [switch] $EmailOnly)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabMail -Config $cfg
$cfoUpn = Get-Upn $cfg.Cfo
$financeAddress = "$script:FinanceAlias@$($cfg.UpnSuffix)"
$officeAddress  = "$script:OfficeAlias@$($cfg.UpnSuffix)"

function Test-Mailbox { param([string] $Upn) try { return [bool](Get-Mailbox -Identity $Upn -ErrorAction Stop) } catch { if ("$_" -match "couldn't be found|not found") { return $false } else { throw } } }

function Set-ProtectCfo {
    # Step 2 · Anti-phishing policy with the CFO on the watch list
    $p = @{
        EnableTargetedUserProtection = [bool]$cfg.ProtectCfo          # break-it line
        TargetedUserProtectionAction = 'Quarantine'
        EnableOrganizationDomainsProtection = $true                   # look-alikes of the firm's own domains
        TargetedDomainProtectionAction = 'Quarantine'
        EnableMailboxIntelligence = $true
        EnableMailboxIntelligenceProtection = $true
        MailboxIntelligenceProtectionAction = 'MoveToJmf'
        PhishThresholdLevel = 3
        EnableFirstContactSafetyTips = $true
        EnableSimilarUsersSafetyTips = $true
        EnableSimilarDomainsSafetyTips = $true
        EnableUnusualCharactersSafetyTips = $true
        EnableSpoofIntelligence = $true
        HonorDmarcPolicy = $true
    }
    # Off means off the list too, so the portal and the script show the same thing.
    $p.TargetedUsersToProtect = if ($cfg.ProtectCfo) { "$($cfg.Cfo.DisplayName);$cfoUpn" } else { $null }
    if (Get-ByName Get-AntiPhishPolicy $script:PhishName) { Invoke-Change "update $script:PhishName" { Set-AntiPhishPolicy -Identity $script:PhishName @p } }
    else {
        if (-not $cfg.ProtectCfo) { $p.Remove('TargetedUsersToProtect') }
        Invoke-Change "create $script:PhishName" { New-AntiPhishPolicy -Name $script:PhishName @p }
    }
    if (-not (Get-ByName Get-AntiPhishRule $script:PhishName)) {
        Invoke-Change "apply $script:PhishName to the finance desk" { New-AntiPhishRule -Name $script:PhishName -AntiPhishPolicy $script:PhishName -SentToMemberOf $financeAddress }
    }
}

function Write-MailFile {
    $rule = { param($r) if ($r) { @{ state = "$($r.State)"; to = @($r.SentToMemberOf | Where-Object { $_ } | ForEach-Object { "$_" }) } } }
    $p = Get-ByName Get-AntiPhishPolicy $script:PhishName; $l = Get-ByName Get-SafeLinksPolicy $script:LinksName; $a = Get-ByName Get-SafeAttachmentPolicy $script:FilesName
    $office = @($cfg.Office | ForEach-Object { Get-Upn $_ }); $finance = @($cfg.Finance | ForEach-Object { Get-Upn $_ })
    @{
        safeFiles = [bool](Get-AtpPolicyForO365 | Select-Object -First 1).EnableATPForSPOTeamsODB
        officeGroupId = "$((Get-LabGroup $script:OfficeAlias).ExternalDirectoryObjectId)"
        groups = @($script:FinanceAlias, $script:OfficeAlias | Where-Object { Get-LabGroup $_ })
        preset = @(Get-PresetRules | ForEach-Object { @{ state = "$($_.State)"
            office  = [bool](Test-PresetCovers -Rule $_ -GroupAddress $officeAddress -GroupName $script:OfficeGroup -Members $office)
            finance = [bool](Test-PresetCovers -Rule $_ -GroupAddress $financeAddress -GroupName $script:FinanceGroup -Members $finance) } })
        phish = $(if ($p) { @{ rule = & $rule (Get-ByName Get-AntiPhishRule $script:PhishName); on = [bool]$p.EnableTargetedUserProtection; users = @($p.TargetedUsersToProtect | Where-Object { $_ } | ForEach-Object { "$_" }); action = "$($p.TargetedUserProtectionAction)"
            ownDomains = [bool]$p.EnableOrganizationDomainsProtection; domainAction = "$($p.TargetedDomainProtectionAction)"; mailbox = [bool]($p.EnableMailboxIntelligence -and $p.EnableMailboxIntelligenceProtection); mailboxAction = "$($p.MailboxIntelligenceProtectionAction)"; threshold = [int]$p.PhishThresholdLevel } })
        links = $(if ($l) { @{ rule = & $rule (Get-ByName Get-SafeLinksRule $script:LinksName); email = [bool]$l.EnableSafeLinksForEmail; teams = [bool]$l.EnableSafeLinksForTeams; office = [bool]$l.EnableSafeLinksForOffice; clickThrough = [bool]$l.AllowClickThrough } })
        files = $(if ($a) { @{ rule = & $rule (Get-ByName Get-SafeAttachmentRule $script:FilesName); on = [bool]$a.Enable; action = "$($a.Action)" } })
    } | ConvertTo-Json -Depth 6 | Set-Content -Path $script:MailFile -Encoding UTF8 -WhatIf:$false
}

if ($Do -eq 'Deploy' -and $EmailOnly) { Write-Step 2 "Anti-phishing: CFO protection $(if ($cfg.ProtectCfo) { 'ON' } else { 'OFF' })"; Set-ProtectCfo }

if ($Do -eq 'Deploy' -and -not $EmailOnly) {
if (-not $WhatIfPreference) {
    foreach ($p in Get-LabPeople) {
        $upn = Get-Upn $p
        for ($i = 0; -not (Test-Mailbox $upn); $i++) {
            if ($i -ge 40) { throw "No mailbox for $($p.Alias) after 20 minutes. Run deploy.ps1 again later." }
            Write-Host "  waiting for the mailbox of $($p.Alias)..."; Start-Sleep -Seconds 30
        }
    }
}
foreach ($g in @{ Name = $script:FinanceGroup; Alias = $script:FinanceAlias; Address = $financeAddress; People = $cfg.Finance }, @{ Name = $script:OfficeGroup; Alias = $script:OfficeAlias; Address = $officeAddress; People = $cfg.Office }) {
    if (-not (Get-LabGroup $g.Alias)) {
        $members = @($g.People | ForEach-Object { Get-Upn $_ })
        Invoke-Change "group $($g.Name)" { New-DistributionGroup -Name $g.Name -Alias $g.Alias -PrimarySmtpAddress $g.Address -Type Security -Members $members }
    }
}

if (-not $WhatIfPreference) {
    # Step 9 needs the group's Entra ID, which arrives a little after the group does.
    for ($i = 0; -not (Get-LabGroup $script:OfficeAlias).ExternalDirectoryObjectId -and $i -lt 20; $i++) { Write-Host '  waiting for the office group to reach Entra ID...'; Start-Sleep -Seconds 30 }
}

# ── Step 1 · Standard preset for the office staff ────────────────────────────
Write-Step 1 'Standard preset security policy for the office staff'
$preset = Get-PresetRules
if ($preset.Count -lt 2) { Write-Portal "turn the Standard preset on once, for the group '$script:OfficeGroup' only (guide Step 1). Microsoft supports no other way to create it." }
else {
    foreach ($r in $preset) {
        if (@($r.SentToMemberOf | ForEach-Object { "$_" }) -contains $officeAddress) { Write-Host '  the preset is scoped to the office staff' }
        else { Write-Warning 'The preset already has a different scope. This script leaves it alone. Check guide Step 1.' }
    }
}

# ── Step 2 · The CFO on the watch list ───────────────────────────────────────
Write-Step 2 "Anti-phishing: CFO protection $(if ($cfg.ProtectCfo) { 'ON' } else { 'OFF' })"
Set-ProtectCfo

# ── Step 3 · Safe Links and Safe Attachments for the finance desk ────────────
Write-Step 3 'Safe Links and Safe Attachments'
$links = @{ EnableSafeLinksForEmail = $true; EnableSafeLinksForTeams = $true; EnableSafeLinksForOffice = $true; ScanUrls = $true; DeliverMessageAfterScan = $true; EnableForInternalSenders = $true; TrackClicks = $true; AllowClickThrough = $false; DisableUrlRewrite = $false }
if (Get-ByName Get-SafeLinksPolicy $script:LinksName) { Invoke-Change "update $script:LinksName" { Set-SafeLinksPolicy -Identity $script:LinksName @links } }
else { Invoke-Change "create $script:LinksName" { New-SafeLinksPolicy -Name $script:LinksName @links } }
if (-not (Get-ByName Get-SafeLinksRule $script:LinksName)) { Invoke-Change "apply $script:LinksName to the finance desk" { New-SafeLinksRule -Name $script:LinksName -SafeLinksPolicy $script:LinksName -SentToMemberOf $financeAddress } }
if (Get-ByName Get-SafeAttachmentPolicy $script:FilesName) { Invoke-Change "update $script:FilesName" { Set-SafeAttachmentPolicy -Identity $script:FilesName -Enable $true -Action Block } }
else { Invoke-Change "create $script:FilesName" { New-SafeAttachmentPolicy -Name $script:FilesName -Enable $true -Action Block } }
if (-not (Get-ByName Get-SafeAttachmentRule $script:FilesName)) { Invoke-Change "apply $script:FilesName to the finance desk" { New-SafeAttachmentRule -Name $script:FilesName -SafeAttachmentPolicy $script:FilesName -SentToMemberOf $financeAddress } }

if ($Enforce -and -not (Get-AtpPolicyForO365 | Select-Object -First 1).EnableATPForSPOTeamsODB) {
    if (-not $WhatIfPreference) { @{ safeFiles = $false } | ConvertTo-Json | Set-Content -Path $script:MailSnapshot -Encoding UTF8 }
    Invoke-Change 'Safe Attachments for SharePoint, OneDrive and Teams (whole tenant)' { Set-AtpPolicyForO365 -EnableATPForSPOTeamsODB $true }
}
}

if ($Do -eq 'Remove') {
Write-Step 3 'Safe Links and Safe Attachments'
if (Get-ByName Get-SafeLinksRule $script:LinksName) { Invoke-Change "remove rule $script:LinksName" { Remove-SafeLinksRule -Identity $script:LinksName -Confirm:$false } }
if (Get-ByName Get-SafeLinksPolicy $script:LinksName) { Invoke-Change "remove policy $script:LinksName" { Remove-SafeLinksPolicy -Identity $script:LinksName -Confirm:$false } }
if (Get-ByName Get-SafeAttachmentRule $script:FilesName) { Invoke-Change "remove rule $script:FilesName" { Remove-SafeAttachmentRule -Identity $script:FilesName -Confirm:$false } }
if (Get-ByName Get-SafeAttachmentPolicy $script:FilesName) { Invoke-Change "remove policy $script:FilesName" { Remove-SafeAttachmentPolicy -Identity $script:FilesName -Confirm:$false } }

Write-Step 2 'Anti-phishing policy'
if (Get-ByName Get-AntiPhishRule $script:PhishName) { Invoke-Change "remove rule $script:PhishName" { Remove-AntiPhishRule -Identity $script:PhishName -Confirm:$false } }
if (Get-ByName Get-AntiPhishPolicy $script:PhishName) { Invoke-Change "remove policy $script:PhishName" { Remove-AntiPhishPolicy -Identity $script:PhishName -Confirm:$false } }

Write-Step 1 'Standard preset: off, if it is the one this lab scoped'
$mine = @(Get-PresetRules | Where-Object { @($_.SentToMemberOf | ForEach-Object { "$_" }) -contains $officeAddress })
if ($mine.Count -eq 2) {
    Invoke-Change 'turn the Standard preset off' { Disable-EOPProtectionPolicyRule -Identity $script:PresetName -Confirm:$false; Disable-ATPProtectionPolicyRule -Identity $script:PresetName -Confirm:$false }
} else { Write-Host '  not scoped by this lab, so left alone' }

if (Test-Path $script:MailSnapshot) {
    Invoke-Change 'Safe Attachments for SharePoint and Teams, back to off' { Set-AtpPolicyForO365 -EnableATPForSPOTeamsODB $false }
    if (-not $WhatIfPreference) { Remove-Item $script:MailSnapshot }
}
Write-Host "`n# Test groups" -ForegroundColor Cyan
foreach ($a in $script:FinanceAlias, $script:OfficeAlias) { if (Get-LabGroup $a) { Invoke-Change "remove group $a" { Remove-DistributionGroup -Identity "$a@$($cfg.UpnSuffix)" -Confirm:$false } } }
}

if (-not $EmailOnly) { Write-MailFile }
Disconnect-ExchangeOnline -Confirm:$false
