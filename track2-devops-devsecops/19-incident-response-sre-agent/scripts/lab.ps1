# T2·19 · helpers for this lab.
$script:LabRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
function Save-State { param($Config, [string] $Name, $Data) ConvertTo-Json -InputObject $Data -Depth 10 | Set-Content (Join-Path $Config.StateDir $Name) -Encoding UTF8 }
function Read-State { param($Config, [string] $Name) $f = Join-Path $Config.StateDir $Name; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Start-Lab {
    param([switch] $Latch, [switch] $New)
    $c = Import-LabConfig -ScriptsDir $PSScriptRoot
    Assert-Gh -Scopes @('repo', 'workflow'); Assert-TestOrg -Config $c -IUnderstandThisIsNotATestOrg:$Latch; $null = Assert-AzLab -Config $c
    $c['Full'] = "$($c.Org)/$($c.Repo)"
    if (-not $New) { $c['Out'] = Get-LabOutput -Config $c; $c['Shop'] = "https://$($c.Out.appNames.shop).azurewebsites.net" }
    return $c
}
function Get-UtcNow { return (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
function Invoke-Kql {
    # Asks Application Insights. Returns rows as objects.
    param($Config, [Parameter(Mandatory)] [string] $Query)
    $f = Join-Path $Config.StateDir 'query.json'; [IO.File]::WriteAllText($f, (@{ query = $Query } | ConvertTo-Json), (New-Object System.Text.UTF8Encoding $false))
    $t = (Invoke-Az @('rest', '--method', 'post', '--resource', 'https://api.applicationinsights.io', '--url', "https://api.applicationinsights.io/v1/apps/$($Config.Out.insightsAppId)/query", '--body', "@$f")).tables[0]
    foreach ($r in $t.rows) { $o = [ordered]@{}; for ($i = 0; $i -lt $t.columns.Count; $i++) { $v = $r[$i]; if ($t.columns[$i].type -eq 'datetime') { $v = ([DateTimeOffset]$v).UtcDateTime.ToString('HH:mm:ss') }; $o[$t.columns[$i].name] = $v }; [pscustomobject]$o }
}
function Get-P95 { param($Config, [string] $Ago = '3m') return @(Invoke-Kql $Config "requests | where timestamp > ago($Ago) and cloud_RoleName == 'shop' and url has '/show/' | summarize p95 = round(percentile(duration, 95)), pages = count(), release = max(application_Version)")[0] }
function Get-Held { param($Config) try { return (Invoke-RestMethod "$($Config.Shop)/holds" -TimeoutSec 30).held } catch { return -1 } }
function Get-Alerts { param($Config) return @((Invoke-Az @('rest', '--method', 'get', '--url', "https://management.azure.com/subscriptions/$($Config.SubscriptionId)/providers/Microsoft.AlertsManagement/alerts?api-version=2019-05-05-preview", '--url-parameters', "targetResourceGroup=$($Config.ResourceGroup)", 'timeRange=1d')).value | ForEach-Object { $_.properties.essentials } | Where-Object { $_.alertRule -like '*alert-t219-shop-slow' } | Sort-Object startDateTime) }
function Start-Flow { param($Config, [string] $Workflow, $Inputs) $since = (Get-Date).AddSeconds(-5); $b = @{ ref = 'main' }; if ($Inputs) { $b.inputs = $Inputs }; $null = Invoke-GhApi -Method POST -Path "repos/$($Config.Full)/actions/workflows/$Workflow/dispatches" -Body $b; return Wait-Run -Repo $Config.Full -Workflow $Workflow -Since $since }
function Get-Marks { param($Config, $Run, [string] $Pattern) return @((Get-RunLog $Config.Full $Run.id) -split "`n" | ForEach-Object { if ($_ -cmatch "Z ($Pattern.*)$") { $Matches[1].Trim() } }) }
function Publish-Release {
    # Copies releases/N into the repo. -Branch: as a pull request branch.
    param($Config, [string] $Version, [string] $Message, [string] $Branch)
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('t219-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        $null = Invoke-Native { & git clone --quiet "https://github.com/$($Config.Full).git" $tmp }; if ($LASTEXITCODE) { throw 'git clone failed' }
        Copy-Item (Join-Path $LabRoot "releases\$Version\*") $tmp -Recurse -Force
        Push-Location $tmp
        try {
            if ($Branch) { $null = Invoke-Native { & git checkout -q -b $Branch } }
            $null = Invoke-Native { & git add -A; & git -c user.name='ms-security-lab' -c user.email='lab@users.noreply.github.com' commit --quiet -m $Message; & git push --quiet origin HEAD }
            if ($LASTEXITCODE) { throw 'git push failed' }
        } finally { Pop-Location }
    } finally { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
}
