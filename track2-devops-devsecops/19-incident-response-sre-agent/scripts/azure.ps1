# T2·19 · Azure and run helpers. Dot-sourced after _common/GitHubLab.ps1.
function Invoke-Az {
    # Runs az, returns parsed JSON. Warnings (stderr) are kept apart so they can't end up inside the JSON.
    param([Parameter(Mandatory)] [string[]] $Arguments, [switch] $AllowNotFound)
    $eap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $all = @(& az @($Arguments + @('--only-show-errors', '-o', 'json')) 2>&1); $code = $LASTEXITCODE } finally { $ErrorActionPreference = $eap }
    $msg = (@($all | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }) | ForEach-Object { "$_" }) -join ' '
    $out = (@($all | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }) | Out-String).Trim()
    if ($code -ne 0) {
        if ($AllowNotFound -and $msg -match 'NotFound|could not be found|not found') { return $null }
        throw "az $($Arguments[0..2] -join ' ') failed: $msg"
    }
    if ($out) { return ($out | ConvertFrom-Json) }
}
function Assert-AzLab {
    # Signed in, and on the one subscription named in config.local.psd1. Never prints the ID.
    param([Parameter(Mandatory)] $Config)
    if (-not (Get-Command az -ErrorAction SilentlyContinue)) { throw 'Azure CLI not found: https://learn.microsoft.com/cli/azure/install-azure-cli' }
    if (-not $Config.SubscriptionId -or $Config.SubscriptionId -like '<*>') { throw 'Put your TEST SubscriptionId in config.local.psd1.' }
    try { $a = Invoke-Az @('account', 'show') } catch { throw 'Azure CLI is not signed in. Run: az login' }
    if ($a.id -ne $Config.SubscriptionId) { throw 'Azure CLI is on a different subscription than config.local.psd1. Run: az account set --subscription <id>' }
    return $a
}
function Get-GitHubSubjectPrefix {
    # Asks GitHub what it will send, so we never type a subject by hand (T2·07).
    param([Parameter(Mandatory)] [string] $Org, [Parameter(Mandatory)] [string] $Repo)
    $c = Invoke-GhApi -Path "repos/$Org/$Repo/actions/oidc/customization/sub"
    if (-not $c.use_default) { throw "$Repo uses a customized OIDC subject. This lab expects the default one." }
    if ($c.sub_claim_prefix) { return $c.sub_claim_prefix.TrimEnd(':') }
    return "repo:$Org/$Repo"
}
function Get-LabOutput {
    # What deploy.ps1 saved in state/ (git-ignored).
    param([Parameter(Mandatory)] $Config)
    $f = Join-Path $Config.StateDir 'outputs.json'
    if (-not (Test-Path $f)) { throw 'Run deploy.ps1 first.' }
    return (Get-Content $f -Raw | ConvertFrom-Json)
}
