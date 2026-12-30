<#
.SYNOPSIS
    T1·22 · Reads the tenant back and prints PASS / FAIL / WARN / MANUAL per step. Changes nothing. Exits 1 if anything FAILs.

.DESCRIPTION
    Works whichever path you took: deploy.ps1 or the click-through guide.
    The CFO check is a fixed rule. It does NOT read ProtectCfo from config.psd1, so the break-it can't hide from it.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -ReadOnly
$mail = Invoke-MailPart -Do Read
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result { param([int] $Step, [string] $Check, [ValidateSet('PASS', 'FAIL', 'WARN', 'MANUAL')] [string] $Status, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }
function Test-Rule { param([int] $Step, [string] $Check, $Ok, [string] $Detail = '') Add-Result $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }
$finance = "$script:FinanceAlias@$($cfg.UpnSuffix)"; $cfoUpn = Get-Upn $cfg.Cfo
function Test-Scope { param($Rule) return ($Rule -and $Rule.state -eq 'Enabled' -and @($Rule.to | Where-Object { $_ -in $finance, $script:FinanceGroup }).Count) }

# ── Step 1 · The preset ──────────────────────────────────────────────────────
$preset = @($mail.preset | Where-Object { $_ })
Test-Rule 1 'Standard preset is on, both halves' ($preset.Count -eq 2 -and @($preset | Where-Object state -ne 'Enabled').Count -eq 0) "$($preset.Count) of 2 rules"
if ($preset) {
    Test-Rule 1 'It covers the office staff' (@($preset | Where-Object office).Count -eq $preset.Count)
    Test-Rule 1 'It does not cover the finance desk (a preset beats a custom policy)' (@($preset | Where-Object { $_.state -eq 'Enabled' -and $_.finance }).Count -eq 0)
}

# ── Step 2 · The CFO (fixed rule) ────────────────────────────────────────────
$p = $mail.phish
Test-Rule 2 'Anti-phishing policy is applied to the finance desk' ($p -and (Test-Scope $p.rule))
if ($p) {
    $listed = @($p.users | Where-Object { $_ -like "*;$cfoUpn" }).Count -gt 0
    Test-Rule 2 'Someone pretending to be the CFO goes to quarantine' ($p.on -and $listed -and $p.action -eq 'Quarantine') $(if (-not $p.on) { 'protection is off' } elseif (-not $listed) { 'the CFO is not on the list' })
    Test-Rule 2 'Look-alikes of our own domains go to quarantine' ($p.ownDomains -and $p.domainAction -eq 'Quarantine')
    Test-Rule 2 'Mailbox intelligence takes action' ($p.mailbox -and $p.mailboxAction -ne 'NoAction')
    Test-Rule 2 'Phishing threshold is 3 or higher' ($p.threshold -ge 3) "$($p.threshold)"
}

# ── Step 3 · Links and files ─────────────────────────────────────────────────
$l = $mail.links; $a = $mail.files
Test-Rule 3 'Safe Links: email, Teams and Office, with no click-through' ($l -and $l.email -and $l.teams -and $l.office -and -not $l.clickThrough -and (Test-Scope $l.rule))
Test-Rule 3 'Safe Attachments: on, action Block' ($a -and $a.on -and $a.action -eq 'Block' -and (Test-Scope $a.rule))
Test-Rule 3 'Safe Attachments also covers SharePoint, OneDrive and Teams (whole tenant)' $mail.safeFiles $(if (-not $mail.safeFiles) { 'deploy.ps1 -Enforce' })

# ── Steps 4 and 5 ────────────────────────────────────────────────────────────
Add-Result 4 'Reported mail opened an investigation, and a person decided' MANUAL 'guide Step 4 (portal only)'
$s = @(Get-LabSimulations)
if ($s.Count) { Test-Rule 5 'Practice phish was accepted and has not failed' ($s[0].status -in 'scheduled', 'running', 'succeeded') "$($s[0].status)" }
else { Add-Result 5 'Practice phish' MANUAL 'not sent: deploy.ps1 -LaunchSimulation' }

# ── Step 6 · Guests ──────────────────────────────────────────────────────────
$spo = Invoke-Graph -Method GET -Path 'v1.0/admin/sharepoint/settings'
Test-Rule 6 'No "Anyone" links in SharePoint and OneDrive (whole tenant)' ($spo.sharingCapability -and $spo.sharingCapability -ne 'externalUserAndGuestSharing') "$($spo.sharingCapability)"
$auth = Invoke-Graph -Method GET -Path 'v1.0/policies/authorizationPolicy'
Test-Rule 6 'Only admins and guest inviters can invite guests (whole tenant)' ($auth.allowInvitesFrom -in 'adminsAndGuestInviters', 'none') "$($auth.allowInvitesFrom)"
Add-Result 6 'Teams: personal accounts cannot start a chat' MANUAL 'guide Step 6'

# ── Steps 7 to 9 · Defender for Cloud Apps ───────────────────────────────────
Add-Result 7 'Discovery report shows the generative AI apps' MANUAL 'guide Step 7 (portal only)'
Add-Result 8 'Apps are tagged sanctioned or unsanctioned' MANUAL 'guide Step 8 (portal only)'
$ca = Get-LabCa
Test-Rule 9 'Conditional Access sends browser sessions to Defender for Cloud Apps' ($ca -and $ca.state -ne 'disabled' -and $ca.sessionControls.cloudAppSecurity.isEnabled) "$($ca.state)"
if ($ca.state -eq 'enabledForReportingButNotEnforced') { Add-Result 9 'Session control is live' WARN 'report-only: no session is controlled yet' }
Add-Result 9 'Session policy exists in Defender' MANUAL 'guide Step 9 (portal only)'

# ── Report ───────────────────────────────────────────────────────────────────
$colour = @{ PASS = 'Green'; FAIL = 'Red'; WARN = 'Yellow'; MANUAL = 'Cyan' }
foreach ($r in $results) { Write-Host ("Step {0,-2} {1,-6} {2}{3}" -f $r.Step, $r.Status, $r.Check, $(if ($r.Detail) { "  ($($r.Detail))" })) -ForegroundColor $colour[$r.Status] }
$n = @{}; foreach ($k in 'PASS', 'FAIL', 'WARN', 'MANUAL') { $n[$k] = @($results | Where-Object Status -eq $k).Count }
Write-Host ("`n{0} PASS · {1} FAIL · {2} WARN · {3} MANUAL" -f $n.PASS, $n.FAIL, $n.WARN, $n.MANUAL)
if ($n.FAIL -gt 0) { exit 1 }
