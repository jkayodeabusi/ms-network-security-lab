<# The hook: a year-long SAS. Shows it working on a loose account, then refused once Shared Key is off.
   Turns Shared Key ON for a few minutes on the lab account only, with a made-up invoice, then puts it back. #>
[CmdletBinding()]
param()
. "$PSScriptRoot\common.ps1"
$rg = $Config.ResourceGroup
$account = (Get-LabOutputs).storageAccount

function Test-Url([string]$Url) {
    try { (Invoke-WebRequest $Url -UseBasicParsing).StatusCode } catch { [int]$_.Exception.Response.StatusCode }
}
try {
    Invoke-Az storage account update -g $rg -n $account --allow-shared-key-access true --set sasPolicy.sasExpirationPeriod=366.00:00:00 sasPolicy.expirationAction=Log -o none
    Start-Sleep 60
    $key = Invoke-Az storage account keys list -g $rg -n $account --query '[0].value' -o tsv
    $keyAuth = @('--account-name', $account, '--account-key', $key)
    $invoice = New-TemporaryFile
    Set-Content $invoice 'INVOICE 0001 (made up)'
    $blob = "invoice-$(Get-Date -Format 'HHmmss').txt"
    Invoke-Az storage blob upload -c invoices -n $blob -f $invoice.FullName @keyAuth -o none
    $expiry = (Get-Date).ToUniversalTime().AddDays(365).ToString('yyyy-MM-ddTHH:mmZ')
    $url = Invoke-Az storage blob generate-sas -c invoices -n $blob --permissions r --expiry $expiry --full-uri @keyAuth -o tsv
    "Year-long SAS while Shared Key is on : HTTP $(Test-Url $url)"
} finally {
    Invoke-Az storage account update -g $rg -n $account --allow-shared-key-access false --set sasPolicy.sasExpirationPeriod=0.01:00:00 sasPolicy.expirationAction=Block -o none
}
Start-Sleep 60
"Same SAS with Shared Key off         : HTTP $(Test-Url $url)"
