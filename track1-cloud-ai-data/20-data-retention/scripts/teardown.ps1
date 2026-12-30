<#
.SYNOPSIS
    T1·20 · Removes only what the lab made: exact names, prefix checked. Run with -WhatIf first.
.DESCRIPTION
    Order matters: label policies, then labels, then retention policies, then the scope.
    Removal takes time. If a label or the scope says it's still in use, wait and run this again.
    A label that is already on a file stops protecting it once the label is deleted. Lab files only.
#>
[CmdletBinding(SupportsShouldProcess)] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabPurview -Config $cfg
$left = 0
function Remove-One {
    [CmdletBinding(SupportsShouldProcess)]
    param([string] $Type, [string] $Key)
    $name = Get-LabName $Key
    if (-not $name.StartsWith("$($cfg.Prefix) ")) { throw "Refusing to remove '$name'." }
    if (-not (Get-Exact -Type $Type -Name $name)) { return }
    try {
        Invoke-Change "Remove $Type '$name'" {
            switch ($Type) {
                'Policy'    { Remove-RetentionCompliancePolicy -Identity $name -Confirm:$false }
                'AppPolicy' { Remove-AppRetentionCompliancePolicy -Identity $name -Confirm:$false }
                'Label'     { Remove-ComplianceTag -Identity $name -Confirm:$false }
                'Scope'     { Remove-AdaptiveScope -Identity $name -Confirm:$false }
            }
        }
    }
    catch { $script:left++; Write-Warning "Not removed yet: '$name'. $($_.Exception.Message)" }
}
foreach ($k in 'AutoMarketing', 'AutoClient', 'PublishPolicy') { Remove-One -Type Policy -Key $k }
foreach ($k in 'ClientLabel', 'MarketingLabel') { Remove-One -Type Label -Key $k }
foreach ($k in 'ChatPolicy', 'CopilotPolicy', 'OldPolicy') { Remove-One -Type AppPolicy -Key $k }
Remove-One -Type Policy -Key EmailPolicy
Remove-One -Type Scope -Key Scope
if ($left) { Write-Host "$left item(s) still there. Wait, then run teardown.ps1 again."; exit 1 }
