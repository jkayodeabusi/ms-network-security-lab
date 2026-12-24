# T2·09 · Azure, Azure DevOps, npm and run helpers. Dot-sourced after _common/GitHubLab.ps1.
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
$script:AdoResource = '499b84ac-1321-427f-aa17-267ca6975798'   # Azure DevOps itself, the same ID in every tenant
function Invoke-Ado {
    # One Azure DevOps REST call with your own az sign-in. The body goes through a file: PS 5.1 breaks the quotes otherwise.
    param([Parameter(Mandatory)] [string] $Url, [string] $Method = 'get', $Body, [switch] $AllowNotFound)
    # az is a .cmd on Windows: an & in an address would cut the command in two. So the part after ? goes in one by one
    $u, $q = $Url -split '\?', 2
    $a = @('rest', '--resource', $script:AdoResource, '--method', $Method, '--url', $u)
    if ($q) { $a += '--url-parameters'; $a += @($q -split '&') }
    $f = $null
    try {
        if ($null -ne $Body) {
            $f = [IO.Path]::GetTempFileName(); [IO.File]::WriteAllText($f, (ConvertTo-Json -InputObject $Body -Depth 10), (New-Object System.Text.UTF8Encoding $false))
            $a += @('--headers', 'Content-Type=application/json', '--body', "@$f")
        }
        return Invoke-Az $a -AllowNotFound:$AllowNotFound
    } finally { if ($f) { Remove-Item $f -Force } }
}
function Assert-AdoLab {
    param([Parameter(Mandatory)] $Config)
    if (-not $Config.AdoOrg -or $Config.AdoOrg -like '<*>') { throw 'Put your TEST AdoOrg (Azure DevOps organization name) in config.local.psd1.' }
    try { $null = Invoke-Ado "https://dev.azure.com/$($Config.AdoOrg)/_apis/projects?api-version=7.1" }
    catch { throw "Can't reach Azure DevOps org from config.local.psd1. It must be connected to the tenant you're signed in to. $_" }
}
function Get-FeedRegistry { param([Parameter(Mandatory)] $Config, [string] $View) "https://pkgs.dev.azure.com/$($Config.AdoOrg)/_packaging/$($Config.Feed)$(if ($View) { "@$View" })/npm/registry/" }
function Invoke-Npm {
    # Runs npm with a short-lived token in a temporary user config, then deletes it. The token is never printed.
    param([Parameter(Mandatory)] [string[]] $Arguments, [Parameter(Mandatory)] [string[]] $Registry)
    $rc = [IO.Path]::GetTempFileName(); $old = $env:NPM_CONFIG_USERCONFIG
    try {
        $t = (Invoke-Az @('account', 'get-access-token', '--resource', $script:AdoResource)).accessToken
        [IO.File]::WriteAllLines($rc, @($Registry | ForEach-Object { ($_ -replace '^https:', '') + ":_authToken=$t" }))
        $env:NPM_CONFIG_USERCONFIG = $rc
        $out = Invoke-Native { & npm.cmd @Arguments } | Out-String
        if ($LASTEXITCODE -ne 0) { throw "npm $($Arguments[0]) failed: $out" }
        return $out.Trim()
    } finally { $env:NPM_CONFIG_USERCONFIG = $old; Remove-Item $rc -Force }
}
function Get-PackagePath { param([string] $Name) if ($Name -match '^@([^/]+)/(.+)$') { "%40$($Matches[1])/$($Matches[2])" } else { $Name } }
function Add-ToView {
    # Promote one version to the view. A promotion can't be taken back (facts F6).
    param([Parameter(Mandatory)] $Config, [Parameter(Mandatory)] [string] $Name, [Parameter(Mandatory)] [string] $Version)
    $u = "https://pkgs.dev.azure.com/$($Config.AdoOrg)/_apis/packaging/feeds/$($Config.Feed)/npm/$(Get-PackagePath $Name)/versions/${Version}?api-version=7.1"
    for ($i = 1; ; $i++) {   # a brand-new feed or version takes a moment to reach every part of Azure DevOps
        try { $null = Invoke-Ado $u -Method patch -Body @{ views = @{ op = 'add'; path = '/views/-'; value = $Config.View } }; return }
        catch { if ("$_" -notmatch 'Not Found|NotFound' -or $i -ge 12) { throw }; Start-Sleep -Seconds 10 }
    }
}
function Start-LabRun {
    param([Parameter(Mandatory)] [string] $Repo, [Parameter(Mandatory)] [string] $Workflow, [hashtable] $Inputs = @{}, [int] $TimeoutSeconds = 900)
    $since = (Get-Date).AddSeconds(-5); $body = @{ ref = 'main' }
    if ($Inputs.Count) { $body.inputs = $Inputs }
    $null = Invoke-GhApi -Method POST -Path "repos/$Repo/actions/workflows/$Workflow/dispatches" -Body $body
    $run = Wait-Run -Repo $Repo -Workflow $Workflow -Since $since -TimeoutSeconds $TimeoutSeconds
    if (-not $run -or $run.status -ne 'completed') { throw "$Workflow didn't finish. Look at it on GitHub, then run this again." }
    $log = Get-RunLog -Repo $Repo -RunId $run.id
    return [pscustomobject]@{ conclusion = $run.conclusion; marks = @([regex]::Matches($log, '(?m)Z (T209-[A-Z0-9-]+)\s*$') | ForEach-Object { $_.Groups[1].Value }) }
}
