<#
.SYNOPSIS
    T1·18 · Removes only what deploy.ps1 made, by exact name. Supports -WhatIf. Asks once unless you pass -Confirm:$false.
.DESCRIPTION
    Not removed here (portal): the device's onboarding, the just-in-time setting.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig; $n = $cfg.Names
Connect-Lab -Config $cfg
if (-not $PSCmdlet.ShouldProcess("everything named '$($cfg.Prefix) ...' that deploy.ps1 made", 'Remove')) {
    if (-not $WhatIfPreference) { return }
}
function Remove-Lab { param([string] $Get, [string] $Remove, [string] $Name)
    if (-not (Get-ByName $Get $Name)) { Write-Host "  gone already  $Name"; return }
    if ($WhatIfPreference) { Write-Host "  would remove  $Name"; return }
    & $Remove -Identity $Name -Confirm:$false; Write-Host "  removed       $Name" }

Remove-Lab Get-TransportRule Remove-TransportRule $n.MailRule            # before the template it points at
Remove-Lab Get-OMEConfiguration Remove-OMEConfiguration $n.Template
foreach ($r in $n.RuleCopilot, $n.RuleDevices, $n.RuleFew, $n.RuleMany) { Remove-Lab Get-DlpComplianceRule Remove-DlpComplianceRule $r }
foreach ($p in $n.Copilot, $n.Devices, $n.Files) { Remove-Lab Get-DlpCompliancePolicy Remove-DlpCompliancePolicy $p }

# The information type goes last: Purview refuses while a rule still uses it.
if (Get-ByName Get-DlpSensitiveInformationType $cfg.SitName) {
    $id = ([xml][System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'sit-rulepack.xml'))).RulePackage.RulePack.id
    if ($WhatIfPreference) { Write-Host "  would remove  $($cfg.SitName)" }
    else {
        try { Remove-DlpSensitiveInformationTypeRulePackage -Identity $id -Confirm:$false; Write-Host "  removed       $($cfg.SitName)" }
        catch { Write-Warning "Still in use. Policies can take a while to go. Run teardown.ps1 again later. ($_)"; exit 1 }
    }
}
