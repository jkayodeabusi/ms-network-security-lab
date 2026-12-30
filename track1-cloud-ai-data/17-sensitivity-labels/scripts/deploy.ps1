<#
.SYNOPSIS
    T1·17 · Classifying Sensitive Data with Microsoft Purview Sensitivity Labels.
    Builds the same end state as guide/click-through.md, step for step.
.DESCRIPTION
    Safe by default: every change supports -WhatIf, and the auto-labelling policy runs in SIMULATION. It labels nothing until you run
    -Enforce, and Microsoft needs one finished simulation before that (it can take 12 hours).
    Needs ExchangeOnlineManagement. Role: Compliance Administrator. Run plant-company.ps1 first, upload-files.ps1 after.
.EXAMPLE
    .\deploy.ps1 -WhatIf
    .\deploy.ps1
    .\deploy.ps1 -LabelOnly     # the break-it: Step 4 only
    .\deploy.ps1 -Enforce       # after the simulation: turn auto-labelling on
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $LabelOnly, [switch] $Enforce)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$co = Get-Company
Connect-LabCompliance -Config $cfg

if ($Enforce) {
    Write-Step 6 'Turn auto-labelling on'
    if ($cfg.TrialLabelProtection -ne 'Encrypt') { throw 'The trial label has no lock (MarkOnly). Restore it before you enforce.' }
    if ($PSCmdlet.ShouldProcess($Names.AutoPolicy, 'label matching files for real')) { Set-AutoSensitivityLabelPolicy -Identity $Names.AutoPolicy -Mode Enable }
    return
}

if (-not $LabelOnly) {
    Write-Step 1 'A pattern: text shaped like a patient number'
    if (-not (Get-OrNull { Get-DlpSensitiveInformationType -Identity $Names.PatientNumber })) {
        if ($PSCmdlet.ShouldProcess($Names.PatientNumber, 'create the custom sensitive information type')) {
            New-DlpSensitiveInformationTypeRulePackage -FileData (ConvertTo-RuleBytes 'patient-number.xml') -Confirm:$false | Out-Null }
    }

    Write-Step 2 'A list: only patients who are really ours (exact data match)'
    if (-not (Get-OrNull { Get-DlpEdmSchema -Identity $Names.EdmStore })) {
        if ($PSCmdlet.ShouldProcess($Names.EdmStore, 'create the EDM schema')) {
            New-DlpEdmSchema -FileData ([IO.File]::ReadAllBytes((Join-Path $script:LabRoot 'rules/edm-schema.xml'))) -Confirm:$false | Out-Null }
    }
    if (-not (Get-OrNull { Get-DlpSensitiveInformationType -Identity $Names.ExactPatient })) {
        if ($PSCmdlet.ShouldProcess($Names.ExactPatient, 'create the EDM sensitive information type')) {
            New-DlpSensitiveInformationTypeRulePackage -FileData (ConvertTo-RuleBytes 'edm-rule.xml') -Confirm:$false | Out-Null }
    }
    Write-Host '  Then upload the hashed list: .\upload-patient-list.ps1'

    Write-Step 3 'A form: the consent form, filled in or not (document fingerprint)'
    if (-not (Get-OrNull { Get-DlpSensitiveInformationType -Identity $Names.ConsentForm })) {
        if ($PSCmdlet.ShouldProcess($Names.ConsentForm, 'create the fingerprint')) {
            New-DlpSensitiveInformationType -Name $Names.ConsentForm -Description 'Brackenfold consent form, blank or completed' -IsExact $false `
                -ThresholdConfig @{ low = 40; medium = 60; high = 80 } -Confirm:$false `
                -FileData ([IO.File]::ReadAllBytes((Join-Path $script:LabRoot 'sample-data/consent-form-blank.docx'))) | Out-Null }
    }
}

Write-Step 4 'The labels'
if (-not $LabelOnly) {
    if (-not (Get-OrNull { Get-Label -Identity $Names.Internal })) {
        if ($PSCmdlet.ShouldProcess($Names.Internal, 'create the label')) {
            New-Label -Name $Names.Internal -DisplayName $Names.Internal -Tooltip 'Everyday work. Not for the public.' -ContentType 'File, Email' `
                -ApplyContentMarkingFooterEnabled $true -ApplyContentMarkingFooterText 'Internal' | Out-Null }
    }
}
$trial = @{
    Tooltip = 'Trial results and patient data. The clinical team can work on it. Contractors can read it.'
    ApplyContentMarkingHeaderEnabled = $true; ApplyContentMarkingHeaderText = 'TRIAL RESTRICTED'
    ApplyWaterMarkingEnabled = $true; ApplyWaterMarkingText = 'TRIAL RESTRICTED'
}
if ($cfg.TrialLabelProtection -eq 'Encrypt') {
    # "Never" matters: auto-labelling can't use an encrypting label with an expiry date on SharePoint files.
    $trial += @{ EncryptionEnabled = $true; EncryptionProtectionType = 'Template'; EncryptionContentExpiredOnDateInDaysOrNever = 'Never'; EncryptionOfflineAccessDays = 0
        EncryptionRightsDefinitions = "$($co.ClinicalMail):$($cfg.ClinicalRights);$($co.ContractorMail):$($cfg.ContractorRights)" }
} else { $trial += @{ EncryptionEnabled = $false } }
$have = Get-OrNull { Get-Label -Identity $Names.Trial }
if ($PSCmdlet.ShouldProcess($Names.Trial, "$(if ($have) { 'update' } else { 'create' }) the label: $($cfg.TrialLabelProtection)")) {
    if ($have) { Set-Label -Identity $Names.Trial @trial }
    else { New-Label -Name $Names.Trial -DisplayName $Names.Trial -ContentType 'File, Email' @trial | Out-Null }
}
Write-Host "  trial label: $($cfg.TrialLabelProtection)"
if ($LabelOnly) { Write-Host "`nStep 4 done, the rest skipped. Check it: .\verify.ps1"; return }

if (-not (Get-OrNull { Get-Label -Identity $Names.Container })) {
    if ($PSCmdlet.ShouldProcess($Names.Container, 'create the label for sites and groups')) {
        New-Label -Name $Names.Container -DisplayName $Names.Container -Tooltip 'For trial sites and teams. Private, no guests.' -ContentType 'Site, UnifiedGroup' `
            -SiteAndGroupProtectionEnabled $true -SiteAndGroupProtectionPrivacy Private -SiteAndGroupProtectionAllowAccessToGuestUsers $false `
            -SiteAndGroupProtectionAllowEmailFromGuestUsers $false | Out-Null }
}

Write-Step 5 'Publish the labels'
if (-not (Get-OrNull { Get-LabelPolicy -Identity $Names.LabelPolicy })) {
    # Only to the operator and the clinical scientist. The contractor gets no labels to pick.
    if ($PSCmdlet.ShouldProcess($Names.LabelPolicy, 'publish three labels to two people')) {
        New-LabelPolicy -Name $Names.LabelPolicy -Labels $Names.Internal, $Names.Trial, $Names.Container -Comment 'T1-17 lab' `
            -ExchangeLocation $cfg.OperatorUpn, "$($cfg.ClinicalUser.Alias)@$($cfg.UpnSuffix)" `
            -AdvancedSettings @{ requiredowngradejustification = 'true' } | Out-Null }
}
if ($PSCmdlet.ShouldProcess('Microsoft Entra ID', 'sync labels, so groups and sites can use them')) { Execute-AzureAdLabelSync | Out-Null }

Write-Step 6 'Auto-labelling, in simulation'
if (-not (Get-OrNull { Get-AutoSensitivityLabelPolicy -Identity $Names.AutoPolicy })) {
    if ($PSCmdlet.ShouldProcess($Names.AutoPolicy, 'create the policy in simulation, for the trial site only')) {
        New-AutoSensitivityLabelPolicy -Name $Names.AutoPolicy -SharePointLocation $co.SiteUrl -ApplySensitivityLabel $Names.Trial -Mode TestWithoutNotifications | Out-Null }
}
if (-not (Get-OrNull { Get-AutoSensitivityLabelRule -Identity $Names.AutoRule })) {
    if ($PSCmdlet.ShouldProcess($Names.AutoRule, "look for: $($cfg.AutoLabelOn -join ', ')")) {
        $types = @(foreach ($k in $cfg.AutoLabelOn) {
            $sit = Get-DlpSensitiveInformationType -Identity $Names[$k]
            $t = @{ id = "$($sit.Id)"; name = $Names[$k]; mincount = '1'; maxcount = '-1'; confidencelevel = 'Medium' }
            if ($k -eq 'ExactPatient') { $t.classifiertype = 'ExactMatch' }
            $t })
        New-AutoSensitivityLabelRule -Name $Names.AutoRule -Policy $Names.AutoPolicy -Workload SharePoint -ContentContainsSensitiveInformation @(
            @{ operator = 'And'; groups = @(@{ name = 'Default'; operator = 'Or'; sensitivetypes = $types }) }) | Out-Null }
}
Write-Host "`nDone. Nothing is labelled yet. Next: upload-patient-list.ps1, then upload-files.ps1, then verify.ps1"
