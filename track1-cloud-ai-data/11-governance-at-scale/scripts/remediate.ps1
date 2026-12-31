# Fixes what already exists: a compliance scan, then one remediation task per modify / deployIfNotExists rule.
[CmdletBinding(SupportsShouldProcess)] param()
. "$PSScriptRoot\common.ps1"
if (-not $PSCmdlet.ShouldProcess($Cfg.ResourceGroup, 'run remediation tasks')) { return }
foreach ($a in 't111-tag', 't111-sqlaudit') {
    az policy remediation create -g $Cfg.ResourceGroup -n "$a-$(Get-Date -Format HHmm)" --resource-discovery-mode ReEvaluateCompliance --policy-assignment "$RgId/providers/Microsoft.Authorization/policyAssignments/$a" `
        --query '{task:name,state:provisioningState,summary:deploymentStatus}' -o json
    Assert-Ok "remediation $a"
}
