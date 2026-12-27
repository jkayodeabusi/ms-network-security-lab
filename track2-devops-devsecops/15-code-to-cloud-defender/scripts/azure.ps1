# T2·15 · Azure helpers. Dot-sourced after _common/GitHubLab.ps1.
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
function Invoke-Arm {
    # One Azure REST call. The body goes through a file: PS 5.1 breaks the quotes otherwise.
    param([Parameter(Mandatory)] [string] $Path, [string] $Method = 'get', $Body, [switch] $AllowNotFound)
    $a = @('rest', '--method', $Method, '--url', "https://management.azure.com$Path"); $f = $null
    try {
        if ($null -ne $Body) { $f = [IO.Path]::GetTempFileName(); [IO.File]::WriteAllText($f, (ConvertTo-Json -InputObject $Body -Depth 10), (New-Object System.Text.UTF8Encoding $false)); $a += @('--headers', 'Content-Type=application/json', '--body', "@$f") }
        return Invoke-Az $a -AllowNotFound:$AllowNotFound
    } finally { if ($f) { Remove-Item $f -Force -WhatIf:$false } }
}
function Get-ImageLabels {
    # Reads the labels on an image in the registry, by its digest. Your own sign-in, a token for a few minutes, nothing printed.
    param([Parameter(Mandatory)] [string] $Registry, [Parameter(Mandatory)] [string] $Repository, [Parameter(Mandatory)] [string] $Digest)
    $server = "$Registry.azurecr.io"; $refresh = (Invoke-Az @('acr', 'login', '--name', $Registry, '--expose-token')).accessToken
    $t = (Invoke-RestMethod -Method Post -Uri "https://$server/oauth2/token" -Body @{ grant_type = 'refresh_token'; service = $server; scope = "repository:${Repository}:pull"; refresh_token = $refresh }).access_token
    $h = @{ Authorization = "Bearer $t"; Accept = 'application/vnd.docker.distribution.manifest.v2+json, application/vnd.oci.image.manifest.v1+json' }
    $m = Invoke-WebRequest -UseBasicParsing -Uri "https://$server/v2/$Repository/manifests/$Digest" -Headers $h
    $m = $(if ($m.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($m.Content) } else { $m.Content }) | ConvertFrom-Json
    $c = Invoke-WebRequest -UseBasicParsing -Uri "https://$server/v2/$Repository/blobs/$($m.config.digest)" -Headers @{ Authorization = "Bearer $t" }
    return ($(if ($c.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($c.Content) } else { $c.Content }) | ConvertFrom-Json).config.Labels
}
