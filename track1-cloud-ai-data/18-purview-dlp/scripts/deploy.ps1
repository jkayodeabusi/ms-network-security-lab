<#
.SYNOPSIS
    T1·18 · Builds the DLP policies, the mail template and the mail rule. Same end state as guide/click-through.md.
.DESCRIPTION
    Without -Enforce, every policy is in SIMULATION and the mail rule only audits. Nothing is blocked.
    -Enforce turns them on. The device and Copilot policies apply to PilotUser only. The mail, files and chat policy covers
    everyone, but it only looks for the lab's made-up code.
    -Only Devices runs Step 4 alone (used by break-it.md). Safe to run again. Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Enforce, [ValidateSet('All', 'Devices')] [string] $Only = 'All')

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig; $n = $cfg.Names
Connect-Lab -Config $cfg
$sit     = @{ Name = $cfg.SitName; minCount = '1' }
$sitMany = @{ Name = $cfg.SitName; minCount = "$($cfg.ManyFrom)" }

function Save-Policy {
    param([string] $Name, [string] $Mode, [hashtable] $Where)
    $have = Get-ByName Get-DlpCompliancePolicy $Name
    if ($have) { if ($PSCmdlet.ShouldProcess($Name, "Set mode $Mode")) { Set-DlpCompliancePolicy -Identity $Name -Mode $Mode } }
    elseif ($PSCmdlet.ShouldProcess($Name, "Create DLP policy, mode $Mode")) { New-DlpCompliancePolicy -Name $Name -Mode $Mode @Where | Out-Null }
    Write-Host "  policy  $Name  ($Mode)"
}
function Save-Rule {
    param([string] $Name, [string] $Policy, [hashtable] $Set)
    if (Get-ByName Get-DlpComplianceRule $Name) {
        if ($PSCmdlet.ShouldProcess($Name, 'Update rule')) {
            try { Set-DlpComplianceRule -Identity $Name @Set }
            catch {
                # Purview refused every rule update in our run while the policy still said Pending.
                if ("$((Get-ByName Get-DlpCompliancePolicy $Policy).DistributionStatus)" -ne 'Pending') { throw }
                $script:late += $Name; Write-Warning "$Name was NOT updated: its policy is still Pending. Run deploy.ps1 again later."; return
            }
        }
    } elseif ($PSCmdlet.ShouldProcess($Name, 'Create rule')) { New-DlpComplianceRule -Name $Name -Policy $Policy @Set | Out-Null }
    Write-Host "  rule    $Name"
}
$script:late = @()
$mode = if ($Enforce) { 'Enable' } else { 'TestWithNotifications' }

# ── Step 1 · Teach Purview what a formulation looks like ─────────────────────
if ($Only -eq 'All') {
    Write-Host 'Step 1 · Sensitive information type'
    if (-not (Get-ByName Get-DlpSensitiveInformationType $cfg.SitName)) {
        if ($PSCmdlet.ShouldProcess($cfg.SitName, 'Upload rule package')) {
            $xml = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'sit-rulepack.xml'))
            $enc = [System.Text.Encoding]::Unicode
            New-DlpSensitiveInformationTypeRulePackage -FileData ([byte[]]($enc.GetPreamble() + $enc.GetBytes($xml))) -Confirm:$false | Out-Null
            for ($i = 0; $i -lt 10 -and -not (Get-ByName Get-DlpSensitiveInformationType $cfg.SitName); $i++) { Start-Sleep -Seconds 15 }
            if (-not (Get-ByName Get-DlpSensitiveInformationType $cfg.SitName)) { throw 'The new information type is not visible yet. Wait a few minutes and run deploy.ps1 again.' }
        }
    }

    # ── Step 2 · One policy for mail, files and chat ─────────────────────────
    Write-Host 'Step 2 · Exchange, SharePoint, OneDrive and Teams'
    Save-Policy $n.Files $mode @{ ExchangeLocation = 'All'; SharePointLocation = 'All'; OneDriveLocation = 'All'; TeamsLocation = 'All' }

    # ── Step 3 · Two rules. Whole recipe book: no. One code: say why ─────────
    Write-Host 'Step 3 · Rule order and override'
    Save-Rule $n.RuleMany $n.Files @{
        ContentContainsSensitiveInformation = $sitMany; AccessScope = 'NotInOrganization'; Priority = 0
        BlockAccess = $true; BlockAccessScope = 'PerUser'; NotifyUser = @('Owner', 'LastModifier')
        NotifyPolicyTipCustomText = 'This looks like a set of formulations. It can''t go outside the company.'
        GenerateAlert = $cfg.OperatorUpn; ReportSeverityLevel = 'High'
    }
    Save-Rule $n.RuleFew $n.Files @{
        ContentContainsSensitiveInformation = $sit; AccessScope = 'NotInOrganization'; Priority = 1
        BlockAccess = $true; BlockAccessScope = 'PerUser'; NotifyUser = @('Owner', 'LastModifier'); NotifyAllowOverride = 'WithJustification'
        NotifyPolicyTipCustomText = 'This has a formulation code in it. If your partner needs it, say why and send it.'
        ReportSeverityLevel = 'Medium'
    }
}

# ── Step 4 · Laptops: paste, upload, USB, print ──────────────────────────────
Write-Host 'Step 4 · Devices'
$groupId = Get-SiteGroupId -Config $cfg
$limits = @(
    @{ Setting = 'RemovableMedia'; Value = 'Warn' }     # Warn = block with override
    @{ Setting = 'Print'; Value = 'Warn' }
)
if ($groupId) {
    # Paste only listens to a website group on the rule. It ignores the Service domains list.
    $limits += @{ Setting = 'PasteToBrowser'; Value = 'Audit'; defaultmessage = 'none'; appgroup = 'none'
                  pasteSensitiveDomainsGroup = @(@{ priority = '1'; id = $groupId; action = 'Block' }) }
    $limits += @{ Setting = 'CloudEgress'; Value = 'Audit'; defaultmessage = 'none'; appgroup = 'none'
                  cloudEgressGroup = @(@{ priority = '1'; id = $groupId; action = 'Block' }) }
}
$step4 = $null; $step6 = $null
try {
    Save-Policy $n.Devices $(if ($Enforce) { $cfg.DevicesMode } else { 'TestWithNotifications' }) @{ EndpointDlpLocation = $cfg.PilotUser }
    Save-Rule $n.RuleDevices $n.Devices @{
        ContentContainsSensitiveInformation = $sit; NotifyUser = @('Owner'); GenerateAlert = $cfg.OperatorUpn; ReportSeverityLevel = 'High'
        EndpointDlpRestrictions = $limits
    }
    if (-not $groupId) { $step4 = "paste and upload are NOT covered. Can't find the website group '$($cfg.SiteGroup)'. See guide Step 4, then run deploy.ps1 again." }
} catch { $step4 = "not built. $_" }
if ($step4) { Write-Warning "Step 4: $step4" }

if ($Only -eq 'All') {
    # ── Step 5 · Defender for Cloud Apps file policies: move them, don't build them (guide only) ──
    Write-Host 'Step 5 · Portal only: guide Step 5'

    # ── Step 6 · The safe way to send it: encrypted, branded, gone in a week ─
    Write-Host 'Step 6 · Partner mail'
    try {
        if (-not (Get-IRMConfiguration).AzureRMSLicensingEnabled) { throw 'Message Encryption is off in this tenant. See guide Step 6.' }
        if (Get-ByName Get-OMEConfiguration $n.Template) {
            if ($PSCmdlet.ShouldProcess($n.Template, 'Update template')) { Set-OMEConfiguration -Identity $n.Template -ExternalMailExpiryInDays $cfg.ExpiryDays }
        } elseif ($PSCmdlet.ShouldProcess($n.Template, 'Create template')) {
            New-OMEConfiguration -Identity $n.Template -ExternalMailExpiryInDays $cfg.ExpiryDays -OTPEnabled $true -PortalText 'Brackenfold Pharma partner mail' `
                -EmailText "Research mail from Brackenfold Pharma. It closes after $($cfg.ExpiryDays) days." | Out-Null
        }
        $mail = @{
            RecipientDomainIs = $cfg.PartnerDomain; SubjectContainsWords = $cfg.PartnerTag
            ApplyRightsProtectionTemplate = 'Encrypt'; ApplyRightsProtectionCustomizationTemplate = $n.Template
            Mode = $(if ($Enforce) { 'Enforce' } else { 'Audit' })
        }
        if (Get-ByName Get-TransportRule $n.MailRule) { if ($PSCmdlet.ShouldProcess($n.MailRule, 'Update mail rule')) { Set-TransportRule -Identity $n.MailRule @mail } }
        elseif ($PSCmdlet.ShouldProcess($n.MailRule, 'Create mail rule')) { New-TransportRule -Name $n.MailRule @mail | Out-Null }
    } catch { $step6 = "not built. $_$(if ((Get-OrganizationConfig).IsDehydrated) { ' This tenant has never been customised: see guide Step 6.' })"; Write-Warning "Step 6: $step6" }

    # ── Step 7 · Copilot: don't answer a prompt with a formulation in it ─────
    Write-Host 'Step 7 · Copilot prompts'
    $where = '[{"Workload":"Applications","Location":"' + $script:CopilotLocation + '","Inclusions":[{"Type":"IndividualResource","Identity":"' + $cfg.PilotUser + '"}]}]'
    Save-Policy $n.Copilot $mode @{ Locations = $where; EnforcementPlanes = @('CopilotExperiences') }
    Save-Rule $n.RuleCopilot $n.Copilot @{ ContentContainsSensitiveInformation = $sit; RestrictAccess = @(@{ setting = 'UploadText'; value = 'Block' }) }
}
Write-Host "`nDone. $(if ($Enforce) { 'Policies are ON.' } else { 'SIMULATION: nothing is blocked. Read the results, then run deploy.ps1 -Enforce.' }) Allow up to 24 h."
if ($step4) { Write-Warning "Step 4 is not finished: $step4" }
if ($step6) { Write-Warning "Step 6 is not finished: $step6" }
if ($script:late) { Write-Warning "Not updated yet: $($script:late -join ', ')" }
if ($step4 -or $step6 -or $script:late) { exit 1 }
