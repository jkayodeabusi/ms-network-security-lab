<#
.SYNOPSIS
    T1·17 · Removes everything the lab made, in order. Try -WhatIf first.
.DESCRIPTION
    Run it twice, in two PowerShell windows:
      .\teardown.ps1 -Part Files       the site, its files, groups and test users (Graph), and the group setting goes back
      .\teardown.ps1 -Part Purview     policies, labels and information types (Security & Compliance)
    Files first: don't delete a label while files you want to keep are locked with it.
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidateSet('Files', 'Purview')] [string] $Part)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if ($Part -eq 'Files') {
    Connect-LabGraph -Config $cfg
    foreach ($g in $Names.SiteGroup, $Names.ClinicalGroup, $Names.ContractorGroup) {
        $hit = Get-ByName -Kind 'groups' -Name $g
        if ($hit -and $PSCmdlet.ShouldProcess($g, 'delete the group and its site')) { Invoke-Graph -Method DELETE -Path "groups/$($hit.id)" | Out-Null }
    }
    foreach ($u in $cfg.ClinicalUser, $cfg.ContractorUser) {
        if ($u.Alias -notlike 't117.*') { throw "Refusing to delete '$($u.Alias)': not a lab user." }
        $hit = @((Invoke-Graph -Path "users?`$filter=userPrincipalName eq '$($u.Alias)@$($cfg.UpnSuffix)'").value)[0]
        if ($hit -and $PSCmdlet.ShouldProcess($u.DisplayName, 'delete the test user')) { Invoke-Graph -Method DELETE -Path "users/$($hit.id)" | Out-Null }
    }
    $before = (Get-Company).GroupSettingBefore
    $set = @((Invoke-Graph -Path 'groupSettings').value | Where-Object displayName -eq 'Group.Unified')[0]
    if ($set -and $before -ne 'True' -and $PSCmdlet.ShouldProcess('Group.Unified', "put EnableMIPLabels back ($before)")) {
        if ($before -eq 'NoSetting') { Invoke-Graph -Method DELETE -Path "groupSettings/$($set.id)" | Out-Null }
        else {
            $values = @($set.values | ForEach-Object { @{ name = $_.name; value = $(if ($_.name -eq 'EnableMIPLabels') { $before } else { $_.value }) } })
            Invoke-Graph -Method PATCH -Path "groupSettings/$($set.id)" -Body @{ values = $values } | Out-Null }
    }
    return
}
Connect-LabCompliance -Config $cfg
function Remove-One { param([string] $What, [scriptblock] $Find, [scriptblock] $Remove)
    if (-not (Get-OrNull $Find)) { Write-Host "  not there: $What"; return }
    if ($PSCmdlet.ShouldProcess($What, 'remove')) { & $Remove | Out-Null; Write-Host "  removed: $What" }
}
Remove-One $Names.AutoRule   { Get-AutoSensitivityLabelRule -Identity $Names.AutoRule }     { Remove-AutoSensitivityLabelRule -Identity $Names.AutoRule -Confirm:$false }
Remove-One $Names.AutoPolicy { Get-AutoSensitivityLabelPolicy -Identity $Names.AutoPolicy } { Remove-AutoSensitivityLabelPolicy -Identity $Names.AutoPolicy -Confirm:$false }
Remove-One $Names.LabelPolicy { Get-LabelPolicy -Identity $Names.LabelPolicy }              { Remove-LabelPolicy -Identity $Names.LabelPolicy -Confirm:$false }
foreach ($l in $Names.Trial, $Names.Container, $Names.Internal) { Remove-One $l { Get-Label -Identity $l } { Remove-Label -Identity $l -Confirm:$false } }
Remove-One $Names.ConsentForm { Get-DlpSensitiveInformationType -Identity $Names.ConsentForm } { Remove-DlpSensitiveInformationType -Identity $Names.ConsentForm -Confirm:$false }
# The exact patient type goes before the schema and before the pattern: it uses both.
Remove-One $Names.ExactPatient { Get-DlpSensitiveInformationType -Identity $Names.ExactPatient } { Remove-DlpSensitiveInformationTypeRulePackage -Identity (Get-RulePackId 'edm-rule.xml') -Confirm:$false }
Remove-One $Names.EdmStore { Get-DlpEdmSchema -Identity $Names.EdmStore } { Remove-DlpEdmSchema -Identity $Names.EdmStore -Confirm:$false }
Remove-One $Names.PatientNumber { Get-DlpSensitiveInformationType -Identity $Names.PatientNumber } { Remove-DlpSensitiveInformationTypeRulePackage -Identity (Get-RulePackId 'patient-number.xml') -Confirm:$false }
