<#
.SYNOPSIS
    T1·18 · Reads the settings back and prints PASS / FAIL / WARN / MANUAL per step. Read-only. Exits 1 if anything FAILs.
.DESCRIPTION
    Works whichever path you took. A policy still in simulation is a WARN. With -Enforced it's a FAIL: use that once you
    believe the policies are on. It never reads DevicesMode from the config, so the break-it can't hide from it.
#>
[CmdletBinding()]
param([switch] $Enforced)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig; $n = $cfg.Names
Connect-Lab -Config $cfg
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result { param([int] $Step, [string] $Check, [ValidateSet('PASS', 'FAIL', 'WARN', 'MANUAL')] [string] $Status, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }
function Test-Rule { param([int] $Step, [string] $Check, $Ok, [string] $Detail = '') Add-Result $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }
function Test-Mode { param([int] $Step, [string] $Name, $Policy)
    $m = if ($Policy) { "$($Policy.Mode)" } else { 'missing' }
    if ($m -eq 'Enable') { Add-Result $Step "$Name is switched on" PASS }
    elseif ($m -like 'Test*' -and -not $Enforced) { Add-Result $Step "$Name is switched on" WARN 'simulation: it blocks nothing yet' }
    else { Add-Result $Step "$Name is switched on" FAIL $(if ($m -like 'Test*') { 'simulation: it blocks nothing' } else { $m }) } }

$policies = @(Get-DlpCompliancePolicy); $rules = @(Get-DlpComplianceRule)
function Get-P { param([string] $Name) @($policies | Where-Object Name -eq $Name)[0] }
function Get-R { param([string] $Name) @($rules | Where-Object Name -eq $Name)[0] }
function Test-UsesSit { param($Rule) return @(ConvertTo-Flat $Rule.ContentContainsSensitiveInformation | Where-Object { $_['name'] -eq $cfg.SitName }).Count -gt 0 }

# ── Step 1 ───────────────────────────────────────────────────────────────────
Test-Rule 1 'Purview knows what a formulation code looks like' (Get-ByName Get-DlpSensitiveInformationType $cfg.SitName)

# ── Step 2 ───────────────────────────────────────────────────────────────────
$files = Get-P $n.Files
Test-Mode 2 'Mail, files and chat policy' $files
$missing = @('ExchangeLocation', 'SharePointLocation', 'OneDriveLocation', 'TeamsLocation' | Where-Object { -not $files -or -not @($files.$_ | Where-Object { $_ }).Count })
Test-Rule 2 'It covers Exchange, SharePoint, OneDrive and Teams' ($missing.Count -eq 0) ($missing -join ', ')

# ── Step 3 ───────────────────────────────────────────────────────────────────
$many = Get-R $n.RuleMany; $few = Get-R $n.RuleFew
Test-Rule 3 'Recipe book: blocked, no override' ($many -and $many.BlockAccess -and (Test-UsesSit $many) -and -not @($many.NotifyAllowOverride | Where-Object { $_ }).Count)
Test-Rule 3 'One code: blocked, unless they say why' ($few -and $few.BlockAccess -and (Test-UsesSit $few) -and "$($few.NotifyAllowOverride)" -match '(?<!out)Justification')
Test-Rule 3 'The stricter rule comes first' ($many -and $few -and $many.Priority -lt $few.Priority)

# ── Step 4 ───────────────────────────────────────────────────────────────────
Test-Mode 4 'Devices policy' (Get-P $n.Devices)
$dev = Get-R $n.RuleDevices; $groupId = Get-SiteGroupId -Config $cfg
foreach ($s in @{ Name = 'PasteToBrowser'; List = 'pasteSensitiveDomainsGroup'; Say = 'Paste' }, @{ Name = 'CloudEgress'; List = 'cloudEgressGroup'; Say = 'Upload' }) {
    $x = Get-DeviceSetting $dev $s.Name
    $hit = if ($x) { @(ConvertTo-Flat $x[$s.List] | Where-Object { $groupId -and $_['id'] -eq $groupId })[0] }
    Test-Rule 4 "$($s.Say) into AI websites is set to block" ($hit -and $hit['action'] -eq 'Block') $(if ($hit) { $hit['action'] } else { 'no AI website group on the rule' })
}
foreach ($s in 'RemovableMedia', 'Print') { $x = Get-DeviceSetting $dev $s; Test-Rule 4 "$s is held back" ($x -and $x['Value'] -in 'Warn', 'Block') $(if ($x) { $x['Value'] }) }
Add-Result 4 'The laptop is onboarded, and just-in-time protection is on' MANUAL 'guide Step 4 (portal only)'
Add-Result 4 'The paste is really stopped' MANUAL 'try it on the test laptop: samples/one-code.txt'

# ── Step 5 ───────────────────────────────────────────────────────────────────
Add-Result 5 'No file policies left behind in Defender for Cloud Apps' MANUAL 'guide Step 5 (portal only)'

# ── Step 6 ───────────────────────────────────────────────────────────────────
$t = Get-ByName Get-OMEConfiguration $n.Template; $r = Get-ByName Get-TransportRule $n.MailRule
Test-Rule 6 'Partner template closes the mail after a set time' ($t -and [int]$t.ExternalMailExpiryInDays -gt 0) "$($t.ExternalMailExpiryInDays) days"
Test-Rule 6 'Mail rule encrypts and uses that template' ($r -and "$($r.ApplyRightsProtectionTemplate)" -and "$($r.ApplyRightsProtectionCustomizationTemplate)" -eq $n.Template)
if ($r) {
    if ("$($r.State)" -eq 'Enabled' -and "$($r.Mode)" -eq 'Enforce') { Add-Result 6 'Mail rule is switched on' PASS }
    else { Add-Result 6 'Mail rule is switched on' $(if ($Enforced) { 'FAIL' } else { 'WARN' }) "$($r.State), $($r.Mode)" }
}

# ── Step 7 ───────────────────────────────────────────────────────────────────
Test-Mode 7 'Copilot policy' (Get-P $n.Copilot)
$c = Get-R $n.RuleCopilot
$up = @(ConvertTo-Flat $c.RestrictAccess | Where-Object { $_['setting'] -eq 'UploadText' })[0]
Test-Rule 7 'Copilot won''t answer a prompt with a formulation in it' ($up -and $up['value'] -eq 'Block' -and (Test-UsesSit $c))

# ── Report ───────────────────────────────────────────────────────────────────
$colour = @{ PASS = 'Green'; FAIL = 'Red'; WARN = 'Yellow'; MANUAL = 'Cyan' }
foreach ($x in $results) { Write-Host ("Step {0,-2} {1,-6} {2}{3}" -f $x.Step, $x.Status, $x.Check, $(if ($x.Detail) { "  ($($x.Detail))" })) -ForegroundColor $colour[$x.Status] }
$c = @{}; foreach ($k in 'PASS', 'FAIL', 'WARN', 'MANUAL') { $c[$k] = @($results | Where-Object Status -eq $k).Count }
Write-Host ("`n{0} PASS · {1} FAIL · {2} WARN · {3} MANUAL" -f $c.PASS, $c.FAIL, $c.WARN, $c.MANUAL)
if ($c.FAIL -gt 0) { exit 1 }
