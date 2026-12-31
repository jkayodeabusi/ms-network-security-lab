# T1-24 - builds both ends of the path. -WhatIf previews the Azure part and changes nothing.
# -Fix closes the path: account keys off, AI key sign-in off, port 80 closed.
# Needs: Owner on the test subscription; EC2, VPC and CloudFormation rights in the web AWS account.
[CmdletBinding(SupportsShouldProcess)] param([switch] $Fix)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg

# Step 1 - Defender CSPM (PAID after the trial, whole subscription, off unless EnableCspm).
if ($cfg.EnableCspm -and -not $Fix -and $PSCmdlet.ShouldProcess('subscription', 'turn on Defender CSPM (PAID after trial)')) {
    Invoke-Az @('provider', 'register', '-n', 'Microsoft.Security', '--wait') | Out-Null
    $before = Get-AzJson @('security', 'pricing', 'show', '-n', 'CloudPosture')
    $file = Join-Path $script:StateDir 'cspm-before.json'
    if (-not (Test-Path $file)) { @{ tier = $before.pricingTier } | ConvertTo-Json | Set-Content $file -Encoding utf8 }
    if ($before.pricingTier -ne 'Standard') { Invoke-Az @('security', 'pricing', 'create', '-n', 'CloudPosture', '--tier', 'Standard') | Out-Null }
    # Turning the plan on from the CLI does not promise the scanners, so ask for them by name.
    Invoke-Az @('security', 'pricing', 'create', '-n', 'CloudPosture', '--tier', 'Standard', '--extensions', 'name=AgentlessVmScanning', 'isEnabled=True', '--extensions', 'name=SensitiveDataDiscovery', 'isEnabled=True') | Out-Null
}

# Step 2 - the Azure end.
$template = Join-Path $script:LabRoot 'bicep\main.bicep'
$open = if ($Fix) { 'false' } else { 'true' }
$ai = if ($cfg.DeployAiEndpoint) { 'true' } else { 'false' }
$common = @('--location', $cfg.Location, '--template-file', $template, '--parameters',
    "location=$($cfg.Location)", "workRg=$($cfg.WorkRg)", "storageName=$($cfg.StorageName)", "aiName=$($cfg.AiName)",
    "deployAiEndpoint=$ai", "allowSharedKey=$open", "aiKeyAuth=$open")
if ($WhatIfPreference) { Invoke-Az (@('deployment', 'sub', 'what-if') + $common); return }
Invoke-Az (@('deployment', 'sub', 'create', '-n', 't124') + $common + @('-o', 'none')) | Out-Null

if ($Fix) {
    # Step 7 - close the AWS door too.
    $s = (Invoke-Aws $cfg $cfg.AwsWebProfile @('cloudformation', 'describe-stacks', '--stack-name', $cfg.AwsStack)).Stacks[0]
    $sg = ($s.Outputs | Where-Object { $_.OutputKey -eq 'SecurityGroupId' }).OutputValue
    $g = (Invoke-Aws $cfg $cfg.AwsWebProfile @('ec2', 'describe-security-groups', '--group-ids', $sg)).SecurityGroups[0]
    if (@($g.IpPermissions | Where-Object { $_ }).Count) {
        Invoke-Aws $cfg $cfg.AwsWebProfile @('ec2', 'revoke-security-group-ingress', '--group-id', $sg, '--protocol', 'tcp', '--port', '80', '--cidr', '0.0.0.0/0') | Out-Null
    }
    'Fixed. Run attack.ps1 (expect BLOCKED), then verify.ps1 -Fixed. The attack path can take up to 24 h to leave the list.'
    return
}

# Step 3 - made-up data. Written with the account key, which -Fix later turns off.
$cs = Get-StorageConnectionString $cfg
$csv = Join-Path $script:StateDir 'subscribers.csv'
$rows = @('name,email,card_last4') + (1..50 | ForEach-Object { "Test Reader $_,reader$_@example.com,$('{0:d4}' -f (1000 + $_))" })
Set-Content $csv $rows -Encoding ascii
Invoke-Az @('storage', 'blob', 'upload', '--connection-string', $cs, '-c', 'subscribers', '-f', $csv, '-n', 'subscribers.csv', '--overwrite', '-o', 'none') | Out-Null

# Step 4 - the AWS end. The key goes in a short-lived parameter file, not on the command line.
$p = Join-Path $script:StateDir 'cfn.parameters.local.json'
$body = Join-Path $script:LabRoot 'aws\web-vm.yaml'
try {
    ConvertTo-Json @(@{ ParameterKey = 'StorageConnectionString'; ParameterValue = $cs }) | Set-Content $p -Encoding ascii
    Invoke-Aws $cfg $cfg.AwsWebProfile @('cloudformation', 'create-stack', '--stack-name', $cfg.AwsStack, '--template-body', "file://$body", '--parameters', "file://$p", '--tags', 'Key=lab,Value=t1-24') | Out-Null
    Invoke-Aws $cfg $cfg.AwsWebProfile @('cloudformation', 'wait', 'stack-create-complete', '--stack-name', $cfg.AwsStack) | Out-Null
}
finally { if (Test-Path $p) { Remove-Item $p -Force } }
'Deployed. Next: connect both AWS accounts (guide step 3), then verify.ps1.'
