<#
.SYNOPSIS
    T1·09 · Deploys the lab. -Stage Before plants the open storage account; the default deploys the fix.
    Supports -WhatIf. Same end state as guide/click-through.md.
.EXAMPLE
    .\deploy.ps1 -Stage Before
    .\deploy.ps1 -WhatIf
    .\deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([ValidateSet('Before', 'After')] [string] $Stage = 'After')

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$me = Invoke-AzJson ad signed-in-user show
if (-not $me) { throw 'Could not read the signed-in user. Run az login.' }

$key = Join-Path $script:StateDir 'lab_key'
if (-not (Test-Path "$key.pub")) { ssh-keygen -q -t rsa -b 3072 -f $key -N '""' | Out-Null }

$values = @{
    stage = $Stage.ToLower(); operatorId = $me.id; operatorName = $me.userPrincipalName; vmSize = $cfg.VmSize
    sshPublicKey = (Get-Content "$key.pub" -Raw).Trim()
    enableSearch = [bool]$cfg.EnableSearch; enableResolver = [bool]$cfg.EnableResolver; operatorIp = "$($cfg.OperatorIp)"
}
$doc = @{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = @{} }
foreach ($k in $values.Keys) { $doc.parameters[$k] = @{ value = $values[$k] } }
$params = Join-Path $script:StateDir 'main.parameters.json'
$doc | ConvertTo-Json -Depth 6 | Set-Content -Path $params -Encoding ascii -WhatIf:$false
$template = Join-Path $script:LabRoot 'bicep\main.bicep'

if ($WhatIfPreference) {
    az group create --name $cfg.ResourceGroup --location $cfg.Location --only-show-errors | Out-Null
    az deployment group what-if --resource-group $cfg.ResourceGroup --template-file $template --parameters "@$params"
    return
}
if (-not $PSCmdlet.ShouldProcess("$($cfg.ResourceGroup) ($Stage)", 'deploy (billed by the hour)')) { return }
az group create --name $cfg.ResourceGroup --location $cfg.Location --only-show-errors | Out-Null
az deployment group create --resource-group $cfg.ResourceGroup --name t109 --template-file $template --parameters "@$params" --only-show-errors --output none
if ($LASTEXITCODE) { throw 'Deployment failed.' }
$names = Get-LabNames -Config $cfg

if ($Stage -eq 'Before') {
    $file = Join-Path $script:StateDir 'patients-sample.csv'
    Set-Content -Path $file -Value $script:SampleText -Encoding ascii
    $ErrorActionPreference = 'Continue'
    foreach ($i in 1..10) {   # the role assignment takes a few minutes to arrive
        az storage blob upload --account-name $names.Storage --container-name records --name patients-sample.csv --file $file --auth-mode login --overwrite --only-show-errors --output none 2>$null
        if (-not $LASTEXITCODE) { break }
        Start-Sleep -Seconds 30
    }
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE) { throw 'Could not upload the made-up sample file.' }
    Write-Host "Planted. Now run .\scan.ps1 and watch the made-up records come back to anyone."
    return
}

# Seed the made-up file from inside the network (nothing outside can write to the account any more).
$b64 = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($script:SampleText))
$seed = @"
T=`$(curl -s -H Metadata:true 'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://storage.azure.com/' | python3 -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')
echo $b64 | base64 -d > /tmp/sample.csv
curl -s -o /dev/null -w 'SEED %{http_code}' -X PUT -H "Authorization: Bearer `$T" -H 'x-ms-version: 2023-11-03' -H 'x-ms-blob-type: BlockBlob' --data-binary @/tmp/sample.csv https://$($names.BlobHost)/$script:SampleBlob
"@
foreach ($i in 1..10) {
    $out = Invoke-OnVm -Config $cfg -Vm 'vm-t109-probe' -Script $seed
    if ($out -match 'SEED 201') { break }
    Start-Sleep -Seconds 30
}
if ($out -notmatch 'SEED 201') { Write-Warning "The sample file was not written: $out" }
Write-Host 'Deployed. Next: .\approve-hospital.ps1, then .\index.ps1 (if EnableSearch), then .\verify.ps1'
