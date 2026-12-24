<#
.SYNOPSIS
    T2·01 · reads the org back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
.DESCRIPTION
    Enterprise-only steps (3, 6, 7, 8) can't be read from a Free org: they read SKIP with the guide step to check by eye.
    Needs: gh with scopes repo, admin:org (plus read:enterprise if you set Enterprise in config.local.psd1).
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'admin:org')
$org = $cfg.Org; $T = New-ResultTable
function Read-State([string] $n) { $f = Join-Path $cfg.StateDir $n; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }

Add-Result $T '1' 'audit ran' $(if (Read-State 'audit-org.json') { 'PASS' } else { 'FAIL' }) 'audit-org.ps1'

$ep = Read-State 'entra-provisioning.json'
if (-not $ep) { Add-Result $T '3' 'Entra provisioning job healthy' 'SKIP' 'needs GHEC + Entra: guide G3, then entra-provisioning-status.ps1' }
else { $bad = @(@($ep | ForEach-Object { $_ }) | Where-Object Result -eq 'FAIL'); Add-Result $T '3' 'Entra provisioning job healthy' $(if ($bad) { 'FAIL' } else { 'PASS' }) (($bad | ForEach-Object Check) -join ', ') }

$b = Read-State 'baseline.json'; $o = Invoke-GhApi -Path "orgs/$org"
foreach ($k in ($cfg.Baseline.Keys | Sort-Object)) {
    if (-not $b) { Add-Result $T '4' $k 'SKIP' 'apply-baseline.ps1 not run'; continue }
    if (@($b.unavailable) -contains $k) { Add-Result $T '4' $k 'INFO' "not available on plan '$($o.plan.name)'"; continue }
    Add-Result $T '4' $k $(if ("$($o.$k)" -eq "$($cfg.Baseline[$k])") { 'PASS' } else { 'FAIL' }) "$($o.$k)"
}

if ($cfg.Enterprise) {
    $streams = $null; try { $streams = @(Invoke-GhApi -Path "enterprises/$($cfg.Enterprise)/audit-log/streams" | ForEach-Object { $_ }) } catch { }
    if ($null -eq $streams) { Add-Result $T '6' 'audit log stream' 'SKIP' 'could not read streams: check the read:audit_log / admin:enterprise scope' }
    else { Add-Result $T '6' 'audit log stream enabled' $(if (@($streams | Where-Object enabled).Count) { 'PASS' } else { 'FAIL' }) (($streams | ForEach-Object stream_type) -join ', ') }
} else { Add-Result $T '6' 'audit log stream' 'SKIP' 'set Enterprise in config.local.psd1 (GHEC trial)' }
Add-Result $T '7' 'Copilot enterprise policies' 'SKIP' 'settings page only: guide G7'
Add-Result $T '8' 'recovery codes stored offline' 'SKIP' 'a person confirms this: guide G8'

$la = Read-State 'leaver-audit.json'
if (-not $la) { Add-Result $T '9' 'leaver audit' 'SKIP' 'leaver-audit.ps1 not run' }
else { Add-Result $T '9' 'no leaver or unknown account has access' $(if ($la.findings -eq 0) { 'PASS' } else { 'FAIL' }) "$($la.findings) of $($la.members) members" }

exit (Show-Results $T (Join-Path $cfg.StateDir 'verify.txt'))
