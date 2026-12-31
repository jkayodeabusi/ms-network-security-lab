<# PASS/FAIL per step. -Expect Healthy (before any attack) or Attack (after send-incident.ps1 and your answer). #>
[CmdletBinding()]
param([ValidateSet('Healthy','Attack')][string]$Expect = 'Healthy')
. "$PSScriptRoot\common.ps1"
$o = Get-LabOutputs
$rg = $Config.ResourceGroup
$arm = 'https://management.azure.com'
$script:fails = 0
function Check([string]$Step, [string]$What, [bool]$Ok) {
    if (-not $Ok) { $script:fails++ }
    '{0}  step {1}  {2}' -f $(if ($Ok) { 'PASS' } else { 'FAIL' }), $Step, $What
}

$si = "$arm$($o.workspaceId)/providers/Microsoft.SecurityInsights"
Check 1 'Sentinel is on the workspace' ([bool](Invoke-Rest get "$si/onboardingStates/default?api-version=2024-03-01"))
$rules = (Invoke-Rest get "$si/alertRules?api-version=2024-03-01").value
Check 3 'Analytics rule enabled' ([bool]($rules | Where-Object { $_.properties.displayName -eq 'T1-26 Intrusion signal' -and $_.properties.enabled }))

$app = Invoke-Rest get "$arm/subscriptions/$(Invoke-Az account show --query id -o tsv)/resourceGroups/$rg/providers/Microsoft.Logic/workflows/playbook-t126-contain?api-version=2019-05-01"
$auto = (Invoke-Rest get "$si/automationRules?api-version=2024-03-01").value
Check 5 'Automation rule enabled and runs the playbook' ([bool]($auto | Where-Object { $_.properties.triggeringLogic.isEnabled -and $_.properties.actions.actionConfiguration.logicAppResourceId -eq $app.id }))
Check 5 'Playbook enabled' ($app.properties.state -eq 'Enabled')
Check 8 'Clinical devices need a human approval' ([bool]$app.properties.parameters.requireApproval.value)

$roles = @(Invoke-Az role assignment list --assignee $o.playbookPrincipalId --all --query '[].roleDefinitionName' -o tsv)
Check 7 "Playbook holds only: Sentinel Responder + Network Contributor on two rule lists ($($roles.Count) assignments)" `
    ($roles.Count -eq 3 -and @($roles -eq 'Network Contributor').Count -eq 2 -and $roles -contains 'Microsoft Sentinel Responder')
$grants = (Invoke-Rest get "https://graph.microsoft.com/v1.0/servicePrincipals/$($o.playbookPrincipalId)/appRoleAssignments").value
Check 7 'Exactly one Graph application permission (revoke sessions)' (@($grants).Count -eq 1)
$mail = Invoke-Rest get "$($app.id -replace '/providers/Microsoft.Logic/.*', '' -replace '^', $arm)/providers/Microsoft.Web/connections/office365-t126?api-version=2016-06-01"
Check 6 'Approval mail connection is authorised' ($mail.properties.statuses.status -contains 'Connected')

# Ask the image server, which nothing ever isolates, who has sent it something in the last minute.
$seen = (Invoke-Az vm run-command invoke -g $rg -n vm-t126-pacs --command-id RunShellScript --scripts 'journalctl -u pacs --since=-60s --no-pager' --query 'value[0].message' -o tsv) -join "`n"
$ward = $seen -match 'from=vm-t126-ward'
$mri = $seen -match 'from=vm-t126-mri'
"      image server heard from: ward=$ward mri=$mri"
if ($Expect -eq 'Healthy') {
    Check 4 'Ward PC is sending' $ward
    Check 4 'MRI workstation is sending' $mri
} else {
    Check 9 'Ward PC is cut off' (-not $ward)
    Check 9 'MRI workstation is still sending images' $mri
    $sent = [datetime](Get-Content (Join-Path $StateDir 'sent.txt'))
    $u = Invoke-Rest get "https://graph.microsoft.com/v1.0/users/$($o.upn)?`$select=signInSessionsValidFromDateTime"
    Check 9 'Test user sessions revoked after the signals were sent' ([datetime]$u.signInSessionsValidFromDateTime -gt $sent)
}
"$script:fails FAIL"
exit [int]($script:fails -gt 0)
