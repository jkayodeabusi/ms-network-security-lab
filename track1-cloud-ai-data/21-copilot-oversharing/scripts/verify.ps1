<#
.SYNOPSIS
    T1·21 · Reads the settings back from SharePoint. PASS, FAIL or SKIP per step. Exit code 1 on any FAIL.
    It checks what is there, never what config says, so the break-it can't hide. assign-licences.ps1 reads its result.
.PARAMETER Enforced
    Also expects the tenant-wide settings from deploy.ps1 -Enforce.
#>
param([switch] $Enforced)
. "$PSScriptRoot\common.ps1"
$cfg = Import-LabConfig
$gate = Join-Path $script:StateDir 'verify.json'
if (Test-Path $gate) { Remove-Item $gate }              # a crash must not leave an old pass behind
Connect-LabSharePoint $cfg
$n = @{ PASS = 0; FAIL = 0; SKIP = 0 }
function Write-Check { param([string] $What, $Ok, [switch] $Skip) $r = if ($Skip) { 'SKIP' } elseif ($Ok) { 'PASS' } else { 'FAIL' }; $n[$r]++; "$r  $What" }

$payrollId = (Get-LabState).PayrollGroupId
$found = [bool](Get-LabSite $cfg)
Write-Check 'Step 0 · the lab site exists' $found
if ($found) {
    $s = Get-SPOSite -Identity $cfg.SiteUrl -Detailed
    Write-Check 'Step 2 · "everyone" is in no site group' (-not (@(Get-EntryGroups $cfg $cfg.Everyone).Count + @(Get-EntryGroups $cfg 'c:0(.s|true').Count))
    Write-Check 'Step 2 · payroll can read the site' ($payrollId -and @(Get-EntryGroups $cfg "c:0t.c|tenant|$payrollId").Count)
    Write-Check 'Step 3 · no sharing outside the company' ("$($s.SharingCapability)" -eq 'Disabled')
    Write-Check 'Step 3 · new links go to named people' ("$($s.DefaultSharingLinkType)" -eq 'Direct')
    if ($Enforced) { Write-Check 'Step 3 · tenant: "everyone" is hidden in the people picker' ((Get-SPOTenant).ShowEveryoneExceptExternalUsersClaim -eq $false) }
    else { Write-Check 'Step 3 · tenant: people picker (only with -Enforced)' -Skip }
    if ($cfg.HasSam) {
        Write-Check 'Step 4 · Copilot cannot discover the site' ($s.RestrictContentOrgWideSearch -eq $true)
        $ids = @($s.RestrictedAccessControlGroups | ForEach-Object { "$_" })
        Write-Check 'Step 4 · payroll only, whatever is shared' ($s.RestrictedAccessControl -eq $true -and $ids.Count -eq 1 -and $ids[0] -eq $payrollId)
    } else { Write-Check 'Step 4 · discovery and access restriction (HasSam is off)' -Skip }
}
@{ Site = $cfg.SiteUrl; When = (Get-Date).ToUniversalTime().ToString('o'); Fail = $n.FAIL } | ConvertTo-Json | Set-Content $gate -Encoding UTF8
"`n$($n.PASS) PASS · $($n.FAIL) FAIL · $($n.SKIP) SKIP"
if ($n.FAIL) { exit 1 } else { exit 0 }
