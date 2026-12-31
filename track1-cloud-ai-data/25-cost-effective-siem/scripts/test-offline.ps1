<# No Azure needed: script syntax, the cost sums, and verify.ps1 against a pretend Azure
   (once healthy, once with the two-year analytics mistake). #>
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"
$script:bad = 0
function Say([bool]$Ok, [string]$Label) { if ($Ok) { "PASS $Label" } else { $script:bad++; "FAIL $Label" } }

foreach ($f in Get-ChildItem $PSScriptRoot -Filter *.ps1) {
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errors)
    Say (-not $errors) "parse $($f.Name)"
}

$price = @{ AnalyticsPerGb = 4.76; AnalyticsRetentionGbMo = 0.12; LakeIngestPerGb = 0.05; LakeProcessPerGb = 0.10; LakeStorageGbMo = 0.023 }
$a = Get-MonthlyCost -Tier Analytics -GbPerDay 50 -RetentionDays 730 -Price $price
$l = Get-MonthlyCost -Tier Lake -GbPerDay 50 -RetentionDays 730 -Price $price
Say ($a.Ingest -eq 7140 -and $a.Retention -eq 3840 -and $a.Total -eq 10980) "analytics, 2 years: $($a.Total)"
Say ($l.Ingest -eq 225 -and $l.Retention -eq 140 -and $l.Total -eq 365) "lake, 2 years: $($l.Total)"
Say ((Get-MonthlyCost -Tier Analytics -GbPerDay 50 -RetentionDays 90 -Price $price).Retention -eq 0) 'first 90 days of retention are free'

# Pretend az for verify.ps1.
function Reply($o) { $global:LASTEXITCODE = 0; ConvertTo-Json $o -Depth 8 }
function az {
    $line = $args -join ' '
    $global:LASTEXITCODE = 0
    $expensive = $global:Expensive
    $cap = $Config.DailyCapGb
    if ($line -like 'account show*') { return '00000000' }
    if ($line -like '*workspace show*') { return Reply @{ id = '/subscriptions/x/resourceGroups/rg/providers/Microsoft.OperationalInsights/workspaces/law'; customerId = 'c'; workspaceCapping = @{ dailyQuotaGb = $cap } } }
    if ($line -like '*onboardingStates*') { return Reply @{ value = @(@{ name = 'default' }) } }
    if ($line -like '*contentPackages*') { return Reply @{ value = @(@{ properties = @{ displayName = 'Common Event Format' } }) } }
    if ($line -like '*dataCollectionRules/*') { return Reply @{ properties = @{ dataFlows = @(@{ outputStream = 'Custom-FirewallAlerts_CL' }) } } }
    if ($line -like '*tables/CommonSecurityLog*') { return Reply @{ properties = @{ plan = $(if ($expensive) { 'Analytics' } else { 'Auxiliary' }); totalRetentionInDays = 730 } } }
    if ($line -like '*tables/FirewallAlerts_CL*') { return Reply @{ properties = @{ plan = 'Analytics' } } }
    if ($line -like '*alertRules*') { return Reply @{ value = @(@{ properties = @{ displayName = 'T1-25 High-severity firewall event'; enabled = $true } }) } }
    if ($line -like 'resource list*') { return '1' }
    if ($line -like '*api.loganalytics.io*') { $global:LASTEXITCODE = 0; return '{"tables":[{"rows":[[3]]}]}' }
    throw "unexpected az $line"
}
foreach ($case in @(@($false, 0), @($true, 1))) {
    $global:Expensive = $case[0]
    $out = & "$PSScriptRoot\verify.ps1"
    $fails = @($out | Where-Object { $_ -like 'FAIL*' }).Count
    Say ($fails -eq $case[1]) "verify, expensive=$($case[0]): $fails FAIL (expected $($case[1]))"
}
Remove-Item function:az
"$script:bad FAIL"
if ($script:bad) { exit 1 }
