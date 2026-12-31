# Reads Azure back. PASS / FAIL / WARN per step.
[CmdletBinding()] param()
. "$PSScriptRoot\common.ps1"
$script:fail = 0
function Check($step, $text, $ok, $soft) {
    if ($ok) { Write-Host "PASS  $step  $text" -ForegroundColor Green }
    elseif ($soft) { Write-Host "WARN  $step  $text" -ForegroundColor Yellow }
    else { Write-Host "FAIL  $step  $text" -ForegroundColor Red; $script:fail++ }
}
$rg = $Cfg.ResourceGroup
$under = az account management-group subscription show --name $Cfg.CorpGroup --subscription $Sub --query id -o tsv 2>$null
Check 'Step 2' 'subscription sits under the Corp group' $under
$set = @(az policy set-definition show -n t111-guardrails --management-group $Cfg.TopGroup --query 'policyDefinitions[].policyDefinitionReferenceId' -o tsv 2>$null).Count
Check 'Step 4' 'initiative holds 6 rules' ($set -eq 6)
$a = az policy assignment show -n t111-audit --scope $Top --query 'parameters.effect.value' -o tsv 2>$null
Check 'Step 5' 'top group assignment is Audit' ($a -eq 'Audit')
$d = az policy assignment show -n t111-enforce --scope $RgId --query 'parameters.effect.value' -o tsv 2>$null
Check 'Step 6' "landing zone effect is Deny (is: $d)" ($d -eq 'Deny')
$untagged = az resource list -g $rg --query "length([?tags.costCenter==null && type!='Microsoft.Sql/servers/databases'])" -o tsv
Check 'Step 7' "resources without costCenter: $untagged" ($untagged -eq 0) $true
$sql = Get-LabName 'Microsoft.Sql/servers'
$aud = az sql server audit-policy show -g $rg -n $sql --query state -o tsv 2>$null
Check 'Step 8' "SQL auditing: $aud" ($aud -eq 'Enabled')
$ex = az policy exemption list -g $rg --disable-scope-strict-match --query "[?name=='t111-old-website'].expiresOn | [0]" -o tsv
Check 'Step 9' "exemption ends $ex" ($ex -and ([datetime]$ex) -gt (Get-Date))
$lock = az lock list -g $rg --query "[?name=='t111-keep-logs'].level | [0]" -o tsv
Check 'Step 10' 'delete lock on the log workspace' ($lock -eq 'CanNotDelete')
$n = az policy state summarize -g $rg --query 'results.nonCompliantResources' -o tsv 2>$null
Check 'Compliance' "non-compliant resources reported: $n (scan can lag 30 minutes)" ([int]$n -gt 0) $true
Write-Host "`n$script:fail FAIL"
exit $script:fail
