# Shared helpers for the T1·06 scripts. Needs Azure CLI with Bicep and an `az login` as Owner of the TEST subscription.
$ErrorActionPreference = 'Stop'
$script:LabRoot = Split-Path $PSScriptRoot -Parent
$script:StateDir = Join-Path $script:LabRoot 'state'
$script:ApiVersion = '2024-05-01'
New-Item -ItemType Directory -Force $script:StateDir | Out-Null

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'config.psd1')
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.SubscriptionId -like 'YOUR-*') { throw 'Put your test subscription ID in scripts/config.local.psd1.' }
    az account set --subscription $cfg.SubscriptionId
    if ($LASTEXITCODE) { throw 'az could not select that subscription. Run az login first.' }
    $cfg
}

function Write-Step([int] $Number, [string] $Title) { Write-Host "`n== Step $Number · $Title" -ForegroundColor Cyan }

# Runs az and returns parsed JSON; throws when az fails.
function Invoke-Az {
    $out = & az @args --only-show-errors --output json
    if ($LASTEXITCODE) { throw "az $($args[0]) $($args[1]) failed. See the message above." }
    if ($out) { $r = ($out -join "`n") | ConvertFrom-Json; $r }   # $r again, so a JSON array comes out item by item
}

function Get-AvnmUrl($Config, [string] $Action) {
    "https://management.azure.com/subscriptions/$($Config.SubscriptionId)/resourceGroups/$($Config.ResourceGroup)/providers/Microsoft.Network/networkManagers/vnm-$($Config.Prefix)/$($Action)?api-version=$script:ApiVersion"
}

function Invoke-AvnmPost($Config, [string] $Action, $Body) {
    $file = Join-Path $script:StateDir "$Action.json"
    $Body | ConvertTo-Json -Depth 5 | Set-Content $file -Encoding ascii
    Invoke-Az rest --method post --url (Get-AvnmUrl $Config $Action) --body "@$file"
}

function Get-AvnmStatus($Config, [string] $Type) {
    @((Invoke-AvnmPost $Config 'listDeploymentStatus' @{ regions = @($Config.Location); deploymentTypes = @($Type) }).value)[0]
}

# Virtual Network Manager changes nothing until the configuration is committed to a region.
# An empty $ConfigIds takes the configuration away again (teardown).
function Publish-AvnmConfig($Config, [ValidateSet('Connectivity', 'SecurityAdmin')] [string] $Type, [string[]] $ConfigIds = @()) {
    Invoke-AvnmPost $Config 'commit' @{ commitType = $Type; targetLocations = @($Config.Location); configurationIds = @($ConfigIds) } | Out-Null
    Write-Host "  committing $Type" -NoNewline
    Start-Sleep -Seconds 20
    foreach ($i in 1..60) {
        $s = Get-AvnmStatus $Config $Type
        if ($s.deploymentStatus -eq 'Deployed') { Write-Host ' deployed'; return }
        if ($s.deploymentStatus -eq 'Failed') { throw "Commit failed: $($s.errorMessage)" }
        if (-not $ConfigIds -and -not $s) { Write-Host ' removed'; return }
        Write-Host '.' -NoNewline; Start-Sleep -Seconds 10
    }
    throw "Commit of $Type did not finish in 10 minutes."
}

# Runs a shell line inside a lab VM (no public IP, no sign-in) and returns what it printed.
function Invoke-VmShell($Config, [string] $App, [string] $Script) {
    # The script goes through a file: az on Windows is a .cmd, and cmd.exe would eat < > and |.
    $file = Join-Path $script:StateDir 'run.sh'
    [System.IO.File]::WriteAllText($file, $Script)
    $r = Invoke-Az vm run-command invoke --resource-group $Config.ResourceGroup --name "vm-$($Config.Prefix)-$App" --command-id RunShellScript --scripts "@$file"
    (($r.value[0].message -split '\[stdout\]')[-1] -split '\[stderr\]')[0].Trim()
}

function Get-VmIp($Config, [string] $App) {
    (Invoke-Az network nic show --resource-group $Config.ResourceGroup --name "nic-$($Config.Prefix)-$App").ipConfigurations[0].privateIPAddress
}

# A real connection from one VM to another: OPEN or BLOCKED.
function Test-Port($Config, [string] $From, [string] $Ip, [int] $Port) {
    Invoke-VmShell $Config $From "timeout 8 bash -c '</dev/tcp/$Ip/$Port' 2>/dev/null && echo OPEN || echo BLOCKED"
}
