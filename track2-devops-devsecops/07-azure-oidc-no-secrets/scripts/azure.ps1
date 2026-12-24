# T2·07 · Azure helpers. Dot-sourced after _common/GitHubLab.ps1.
$script:FicApi = '2025-01-31-preview'   # the version that can also read flexible credentials (facts E5, E7)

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
    # Asks GitHub what it will send, so we never type a subject by hand (facts O4, O5).
    param([Parameter(Mandatory)] [string] $Org, [Parameter(Mandatory)] [string] $Repo)
    $c = Invoke-GhApi -Path "repos/$Org/$Repo/actions/oidc/customization/sub"
    if (-not $c.use_default) { throw "$Repo uses a customized OIDC subject. This lab expects the default one." }
    if ($c.sub_claim_prefix) { return $c.sub_claim_prefix.TrimEnd(':') }
    $r = Invoke-GhApi -Path "repos/$Org/$Repo"
    if ($c.use_immutable_subject) { return "repo:$($r.owner.login)@$($r.owner.id)/$($r.name)@$($r.id)" }
    return "repo:$($r.owner.login)/$($r.name)"
}

function Get-FederatedCredential {
    param([Parameter(Mandatory)] $Config)
    $u = "https://management.azure.com/subscriptions/$($Config.SubscriptionId)/resourceGroups/$($Config.ResourceGroup)/providers/Microsoft.ManagedIdentity/userAssignedIdentities/$($Config.IdentityName)/federatedIdentityCredentials?api-version=$script:FicApi"
    return @((Invoke-Az @('rest', '--method', 'get', '--url', $u)).value)
}

function New-ParameterFile {
    # Values go to az in a file in state/ (git-ignored), not on the command line.
    param([Parameter(Mandatory)] [hashtable] $Values, [Parameter(Mandatory)] [string] $Path)
    $p = @{}; foreach ($k in $Values.Keys) { $p[$k] = @{ value = $Values[$k] } }
    $json = @{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = $p } | ConvertTo-Json -Depth 5
    [IO.File]::WriteAllText($Path, $json, (New-Object System.Text.UTF8Encoding $false))
}

function Start-LabRun {
    # Starts a workflow, waits for it, and returns what it printed.
    param([Parameter(Mandatory)] [string] $Repo, [Parameter(Mandatory)] [string] $Workflow, [string] $Ref = 'main', [switch] $NeedsApproval)
    $since = (Get-Date).AddSeconds(-5)
    $null = Invoke-GhApi -Method POST -Path "repos/$Repo/actions/workflows/$Workflow/dispatches" -Body @{ ref = $Ref }
    if ($NeedsApproval) { Write-Host "  >>  Approve it in the browser: repo > Actions > $Workflow > Review deployments. Waiting up to 20 minutes." -ForegroundColor Yellow }
    $run = Wait-Run -Repo $Repo -Workflow $Workflow -Since $since -TimeoutSeconds $(if ($NeedsApproval) { 1200 } else { 300 })
    if (-not $run) { throw "$Workflow did not start" }
    if ($run.status -ne 'completed') { throw "$Workflow is still '$($run.status)'. Approve or cancel it on GitHub, then run this again." }
    $job = @((Invoke-GhApi -Path "repos/$Repo/actions/runs/$($run.id)/jobs").jobs)[0]
    $notes = @(Invoke-GhApi -Path "repos/$Repo/check-runs/$($job.id)/annotations" | Where-Object { $_ } | ForEach-Object message)
    $log = if (@($job.steps).Count) { Get-RunLog -Repo $Repo -RunId $run.id } else { '' }
    return [pscustomobject]@{
        conclusion = $run.conclusion; steps = @($job.steps).Count; annotations = $notes; log = $log
        # Printed lines only: the log also repeats the script's own text, in colour codes, right after the timestamp
        marks = @([regex]::Matches($log, '(?m)Z (T207-[A-Z-]+)\s*$') | ForEach-Object { $_.Groups[1].Value })
        aadsts = @([regex]::Matches($log, 'AADSTS\d+') | ForEach-Object Value | Select-Object -Unique)
    }
}
