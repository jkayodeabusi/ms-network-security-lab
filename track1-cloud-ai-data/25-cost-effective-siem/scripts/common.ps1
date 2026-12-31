$ErrorActionPreference = 'Stop'
$Config = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'config.psd1')
$local = Join-Path $PSScriptRoot 'config.local.psd1'   # git-ignored overrides
if (Test-Path $local) { (Import-PowerShellDataFile $local).GetEnumerator() | ForEach-Object { $Config[$_.Key] = $_.Value } }
$StateDir = Join-Path $PSScriptRoot '..\state'
New-Item -ItemType Directory -Force $StateDir | Out-Null

function Invoke-Az {
    $out = & az @args
    if ($LASTEXITCODE -ne 0) { throw "az $($args -join ' ' -replace 'Password=\S+', 'Password=<hidden>') failed" }
    $out
}

function Get-LabOutputs {
    $file = Join-Path $StateDir 'outputs.json'
    if (-not (Test-Path $file)) { throw 'Run deploy.ps1 first.' }
    Get-Content $file -Raw | ConvertFrom-Json
}

function Get-TableUrl([string]$Table) {
    $sub = Invoke-Az account show --query id -o tsv
    "https://management.azure.com/subscriptions/$sub/resourceGroups/$($Config.ResourceGroup)/providers/Microsoft.OperationalInsights/workspaces/$($Config.Workspace)/tables/$($Table)?api-version=2025-07-01"
}

# A Log Analytics query through REST: the CLI command needs an extension.
function Get-RowCount([string]$WorkspaceId, [string]$Table) {
    $body = Join-Path $StateDir 'query.json'
    @{ query = "$Table | where TimeGenerated > ago(1d) | count" } | ConvertTo-Json | Set-Content $body -Encoding ascii
    $r = Invoke-Az rest --method post --resource https://api.loganalytics.io --url "https://api.loganalytics.io/v1/workspaces/$WorkspaceId/query" --body "@$body" -o json | ConvertFrom-Json
    [int]$r.tables[0].rows[0][0]
}

# Monthly cost once the retention period has filled up. Pure, so it can be tested offline.
function Get-MonthlyCost {
    param([ValidateSet('Analytics','Lake')][string]$Tier, [double]$GbPerDay, [int]$RetentionDays, [hashtable]$Price)
    $month = $GbPerDay * 30
    if ($Tier -eq 'Analytics') {
        $ingest = $month * $Price.AnalyticsPerGb
        $keep = $GbPerDay * [math]::Max(0, $RetentionDays - 90) * $Price.AnalyticsRetentionGbMo
    } else {
        $ingest = $month * ($Price.LakeIngestPerGb + $Price.LakeProcessPerGb)
        $keep = $GbPerDay * $RetentionDays / 6 * $Price.LakeStorageGbMo
    }
    [pscustomobject]@{ Tier = $Tier; Ingest = [math]::Round($ingest, 0); Retention = [math]::Round($keep, 0); Total = [math]::Round($ingest + $keep, 0) }
}
