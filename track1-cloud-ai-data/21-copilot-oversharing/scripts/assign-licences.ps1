<#
.SYNOPSIS
    T1·21 · Step 6 · Gives the pilot group its Copilot licences, but only after a fresh verify.ps1 with 0 FAIL.
    Graph scopes: LicenseAssignment.ReadWrite.All, Organization.Read.All. Uses licences you already own. It never buys any.
#>
[CmdletBinding(SupportsShouldProcess)] param()
. "$PSScriptRoot\common.ps1"
$cfg = Import-LabConfig
# The gate: no clean site, no Copilot.
$file = Join-Path $script:StateDir 'verify.json'
if (-not (Test-Path $file)) { throw 'GATE CLOSED: run verify.ps1 first.' }
$v = Get-Content $file -Raw | ConvertFrom-Json
$when = if ($v.When -is [datetime]) { $v.When.ToUniversalTime() } else { [datetime]::Parse($v.When, $null, 'RoundtripKind') }
if ($v.Site -ne $cfg.SiteUrl) { throw 'GATE CLOSED: the last verify.ps1 looked at a different site.' }
if ([int]$v.Fail -gt 0) { throw "GATE CLOSED: verify.ps1 found $($v.Fail) FAIL. Fix the site before anyone gets Copilot." }
if (((Get-Date).ToUniversalTime() - $when).TotalMinutes -gt $cfg.GateMinutes) { throw 'GATE CLOSED: the last verify.ps1 is too old. Run it again.' }
'GATE OPEN  the site is fixed'
if (-not $cfg.EnableLicence) { 'EnableLicence is off in config, so no licence was assigned.'; return }

$groupId = (Get-LabState).PilotGroupId
if (-not $groupId) { throw 'Run plant-graph.ps1 first.' }
Connect-LabGraph $cfg -Scopes 'LicenseAssignment.ReadWrite.All', 'Organization.Read.All' -ExpectUser $cfg.OperatorUpn
$g = 'https://graph.microsoft.com/v1.0'
$skus = @((Invoke-MgGraphRequest -Method GET -Uri "$g/subscribedSkus").value)
$sku = @($skus | Where-Object { $_.skuPartNumber -eq $cfg.CopilotSku })[0]
if (-not $sku) { throw "This tenant has no '$($cfg.CopilotSku)' licence. It has: $(@($skus | ForEach-Object { $_.skuPartNumber }) -join ', ')" }
if ($PSCmdlet.ShouldProcess($cfg.PilotGroup, "Assign $($cfg.CopilotSku)")) {
    $null = Invoke-MgGraphRequest -Method POST -Uri "$g/groups/$groupId/assignLicense" -ContentType 'application/json' -Body (@{ addLicenses = @(@{ skuId = $sku.skuId; disabledPlans = @() }); removeLicenses = @() } | ConvertTo-Json -Depth 5)
    Set-LabState 'LicenceSkuId' $sku.skuId
    "assigned $($cfg.CopilotSku) to $($cfg.PilotGroup)"
}
