# Three requests the guardrails should refuse. Anything that gets through is reported and deleted.
[CmdletBinding()] param()
. "$PSScriptRoot\common.ps1"
$rg = $Cfg.ResourceGroup
$name = 't111bad' + (Get-Random -Maximum 999999)

function Test-Refused($label, [scriptblock]$request, [scriptblock]$cleanup) {
    $out = (& $request 2>&1 | Out-String -Width 5000)
    if ($LASTEXITCODE -eq 0) { Write-Host "ALLOWED  $label" -ForegroundColor Red; & $cleanup }
    elseif ($out -match 'RequestDisallowedByPolicy') { Write-Host "DENIED   $label" -ForegroundColor Green }
    else { Write-Host "ERROR    $label (not a policy refusal)" -ForegroundColor Yellow; Write-Host $out }
}

Test-Refused 'public storage account' {
    az storage account create -g $rg -n $name -l $Cfg.Location --sku Standard_LRS --allow-blob-public-access true -o none
} { az storage account delete -g $rg -n $name --yes }

Test-Refused "storage in $($Cfg.BlockedLocation)" {
    az storage account create -g $rg -n "${name}x" -l $Cfg.BlockedLocation --sku Standard_LRS --allow-blob-public-access false -o none
} { az storage account delete -g $rg -n "${name}x" --yes }

$ai = Get-LabName 'Microsoft.CognitiveServices/accounts'
$ver = az cognitiveservices account list-models -g $rg -n $ai --query "[?name=='$($Cfg.BlockedModel)'].version | [0]" -o tsv
Test-Refused "unapproved model $($Cfg.BlockedModel)" {
    az cognitiveservices account deployment create -g $rg -n $ai --deployment-name t111-try --model-name $Cfg.BlockedModel `
        --model-version $ver --model-format OpenAI --sku-name $Cfg.BlockedSku --sku-capacity 1 -o none
} { az cognitiveservices account deployment delete -g $rg -n $ai --deployment-name t111-try }

# And one that should go through: the approved model
$ok = az cognitiveservices account list-models -g $rg -n $ai --query "[?name=='$($Cfg.ApprovedModel)'].version | [0]" -o tsv
az cognitiveservices account deployment create -g $rg -n $ai --deployment-name t111-approved --model-name $Cfg.ApprovedModel `
    --model-version $ok --model-format OpenAI --sku-name $Cfg.ApprovedSku --sku-capacity 1 -o none
if ($LASTEXITCODE -eq 0) {
    Write-Host "ALLOWED  approved model $($Cfg.ApprovedModel) (expected)" -ForegroundColor Green
    az cognitiveservices account deployment delete -g $rg -n $ai --deployment-name t111-approved
} else { Write-Host "ERROR    approved model $($Cfg.ApprovedModel) was not deployed" -ForegroundColor Yellow }
