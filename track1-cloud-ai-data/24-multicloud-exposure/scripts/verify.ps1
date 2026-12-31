# T1-24 - reads the settings back and prints PASS, FAIL, WAIT or INFO per step. Changes nothing.
# -Fixed checks the closed state. Needs: Reader and Security Reader; read rights in both AWS accounts.
[CmdletBinding()] param([switch] $Fixed)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg
$script:fail = 0
function Check([string] $Step, [bool] $Ok, [string] $What) {
    if ($Ok) { "PASS  Step $Step  $What" } else { $script:fail++; "FAIL  Step $Step  $What" }
}
$plan = Get-AzJson @('security', 'pricing', 'show', '-n', 'CloudPosture')
Check 1 ($plan.pricingTier -eq 'Standard') "Defender CSPM on the subscription is $($plan.pricingTier)"
$scan = @($plan.extensions | Where-Object { $_.name -eq 'AgentlessVmScanning' -and "$($_.isEnabled)" -eq 'True' })
Check 1 ($scan.Count -eq 1) 'agentless machine scanning is on for Azure'

$st = Get-AzJson @('storage', 'account', 'show', '-g', $cfg.WorkRg, '-n', $cfg.StorageName)
$keys = $st.allowSharedKeyAccess -ne $false
Check 2 ($st.allowBlobPublicAccess -eq $false) 'no anonymous blob access'
if ($Fixed) { Check 7 (-not $keys) 'account keys are turned off' } else { Check 2 $keys 'account keys work (the flaw)' }

$connectors = @(Get-AwsConnectors $cfg)
foreach ($pair in @(@('web', $cfg.AwsWebProfile), @('other', $cfg.AwsOtherProfile))) {
    $id = Get-AwsAccountId $cfg $pair[1]
    $c = @($connectors | Where-Object { $_.properties.hierarchyIdentifier -eq $id })
    Check 3 ($c.Count -eq 1) "the $($pair[0]) AWS account is connected"
    if ($c.Count) {
        $o = @($c[0].properties.offerings | Where-Object { $_.offeringType -eq 'DefenderCspmAws' })
        Check 3 ($o.Count -eq 1 -and $o[0].vmScanners.enabled -eq $true) "the $($pair[0]) account has Defender CSPM with agentless scanning"
    }
}

$s = (Invoke-Aws $cfg $cfg.AwsWebProfile @('cloudformation', 'describe-stacks', '--stack-name', $cfg.AwsStack)).Stacks[0]
$sg = ($s.Outputs | Where-Object { $_.OutputKey -eq 'SecurityGroupId' }).OutputValue
$g = (Invoke-Aws $cfg $cfg.AwsWebProfile @('ec2', 'describe-security-groups', '--group-ids', $sg)).SecurityGroups[0]
$world = @($g.IpPermissions | Where-Object { @($_.IpRanges | Where-Object { $_.CidrIp -eq '0.0.0.0/0' }).Count }).Count -gt 0
if ($Fixed) { Check 7 (-not $world) 'the web server is closed to the internet' } else { Check 4 $world 'the web server is open to the internet on port 80 (the flaw)' }

if ($cfg.DeployAiEndpoint) {
    $ai = Get-AzJson @('cognitiveservices', 'account', 'show', '-g', $cfg.WorkRg, '-n', $cfg.AiName)
    $aiKeys = $ai.properties.disableLocalAuth -ne $true
    if ($Fixed) { Check 7 (-not $aiKeys) 'the AI endpoint takes Entra ID only' } else { Check 6 $aiKeys 'the AI endpoint accepts a key from the internet (the flaw)' }
}

# Step 5 - what Defender has worked out. These arrive hours after onboarding.
$paths = Search-Graph $cfg "securityresources | where type == 'microsoft.security/attackpaths' | project name, displayName = tostring(properties.displayName), body = tostring(properties)"
$mine = @($paths | Where-Object { $_.body -match [regex]::Escape($cfg.StorageName) })
if ($mine.Count) { $mine | ForEach-Object { "INFO  Step 5  attack path: $($_.displayName)" } }
elseif ($Fixed) { 'INFO  Step 5  no attack path reaches the lab storage account' }
else { "WAIT  Step 5  no attack path to the lab storage account yet ($($paths.Count) path(s) in the subscription). Allow up to 24 h." }

"$script:fail FAIL"
