# T1-24 - removes what the lab created. -WhatIf previews.
# The connectors' own CloudFormation stacks (guide step 3) are removed if named t124-defender-connector.
[CmdletBinding(SupportsShouldProcess)] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg

$r = Invoke-CliRaw aws @('cloudformation', 'describe-stacks', '--stack-name', $cfg.AwsStack, '--profile', $cfg.AwsWebProfile, '--region', $cfg.AwsRegion)
if ($r.Ok -and $PSCmdlet.ShouldProcess($cfg.AwsStack, 'delete the web server stack')) {
    Invoke-Aws $cfg $cfg.AwsWebProfile @('cloudformation', 'delete-stack', '--stack-name', $cfg.AwsStack) | Out-Null
    Invoke-Aws $cfg $cfg.AwsWebProfile @('cloudformation', 'wait', 'stack-delete-complete', '--stack-name', $cfg.AwsStack) | Out-Null
}
# The connector roles (guide step 3), if they were made with the stack name below.
foreach ($p in $cfg.AwsWebProfile, $cfg.AwsOtherProfile) {
    $has = Invoke-CliRaw aws @('cloudformation', 'describe-stacks', '--stack-name', 't124-defender-connector', '--profile', $p, '--region', $cfg.AwsRegion)
    if ($has.Ok -and $PSCmdlet.ShouldProcess("t124-defender-connector ($p)", 'delete the connector roles')) {
        Invoke-Aws $cfg $p @('cloudformation', 'delete-stack', '--stack-name', 't124-defender-connector') | Out-Null
        Invoke-Aws $cfg $p @('cloudformation', 'wait', 'stack-delete-complete', '--stack-name', 't124-defender-connector') | Out-Null
    }
}
# Only the connectors for this lab's two accounts.
$ids = @((Get-AwsAccountId $cfg $cfg.AwsWebProfile), (Get-AwsAccountId $cfg $cfg.AwsOtherProfile))
foreach ($c in @(Get-AwsConnectors $cfg | Where-Object { $ids -contains $_.properties.hierarchyIdentifier })) {
    if ($PSCmdlet.ShouldProcess($c.name, 'delete the AWS connector')) {
        Invoke-Az @('rest', '--method', 'delete', '--url', "https://management.azure.com$($c.id)?api-version=$script:ConnectorApi") | Out-Null
    }
}
if ((Invoke-Az @('group', 'exists', '-n', $cfg.WorkRg)) -eq 'true' -and $PSCmdlet.ShouldProcess($cfg.WorkRg, 'delete resource group')) {
    Invoke-Az @('group', 'delete', '-n', $cfg.WorkRg, '--yes') | Out-Null
    if ($cfg.DeployAiEndpoint) {
        Invoke-CliRaw az @('cognitiveservices', 'account', 'purge', '-l', $cfg.Location, '-g', $cfg.WorkRg, '-n', $cfg.AiName) | Out-Null
    }
}
$file = Join-Path $script:StateDir 'cspm-before.json'
if ((Test-Path $file) -and $PSCmdlet.ShouldProcess('subscription', 'put Defender CSPM back')) {
    $before = Get-Content $file -Raw | ConvertFrom-Json
    Invoke-Az @('security', 'pricing', 'create', '-n', 'CloudPosture', '--tier', $before.tier) | Out-Null
    Remove-Item $file
}
'Read back:'
"  resource group exists: $(Invoke-Az @('group', 'exists', '-n', $cfg.WorkRg))"
"  AWS connectors for the lab accounts: $(@(Get-AwsConnectors $cfg | Where-Object { $ids -contains $_.properties.hierarchyIdentifier }).Count)"
"  Defender CSPM: $(Invoke-Az @('security', 'pricing', 'show', '-n', 'CloudPosture', '--query', 'pricingTier', '-o', 'tsv'))"
'By hand only if you named the connector stack something other than t124-defender-connector: delete it in each AWS account.'
