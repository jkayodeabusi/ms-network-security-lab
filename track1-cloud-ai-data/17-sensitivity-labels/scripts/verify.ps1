<#
.SYNOPSIS
    T1·17 · Reads the tenant back and prints PASS / FAIL / WARN / MANUAL per step. Read-only. Exits 1 if anything FAILs.
.DESCRIPTION
    Works whichever path you took: deploy.ps1 or the click-through guide. The lock check is a fixed rule. It doesn't read
    TrialLabelProtection from config.psd1, so the break-it can't hide from it.
#>
[CmdletBinding()] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$co = Get-Company
Connect-LabCompliance -Config $cfg
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result { param([int] $Step, [string] $Check, [string] $Status, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }
function Test-Rule { param([int] $Step, [string] $Check, $Ok, [string] $Detail = '') Add-Result $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

# ── Steps 1 to 3 · The three ways to find it ─────────────────────────────────
Test-Rule 1 'The patient number type exists' (Get-OrNull { Get-DlpSensitiveInformationType -Identity $Names.PatientNumber })
Test-Rule 2 'The EDM schema exists' (Get-OrNull { Get-DlpEdmSchema -Identity $Names.EdmStore })
Test-Rule 2 'The exact patient type exists' (Get-OrNull { Get-DlpSensitiveInformationType -Identity $Names.ExactPatient })
Test-Rule 3 'The consent form fingerprint exists' (Get-OrNull { Get-DlpSensitiveInformationType -Identity $Names.ConsentForm })
# Ask the service itself: a real patient, an example number, and a plain sentence.
$real = Import-Csv (Join-Path $script:LabRoot 'sample-data/patient-ids.csv') | Select-Object -First 1
$tests = @(
    @{ What = 'a real patient';     Text = "Patient $($real.PatientID) $($real.FamilyName) born $($real.DateOfBirth)"; Shape = $true;  Exact = $true }
    @{ What = 'an example number';  Text = 'Patient BF-100001-C is an example for training';                           Shape = $true;  Exact = $false }
    @{ What = 'a plain sentence';   Text = 'Tuesday is baked potatoes in the canteen';                                 Shape = $false; Exact = $false })
foreach ($t in $tests) {
    try { $hit = @((Test-DataClassification -TextToClassify $t.Text).ClassificationResults.ClassificationName) }
    catch { Add-Result 1 "Text test: $($t.What)" WARN "could not run: $("$_".Split("`n")[0])"; continue }
    Test-Rule 1 "Pattern, $($t.What): $(if ($t.Shape) { 'found' } else { 'ignored' })" (($hit -contains $Names.PatientNumber) -eq $t.Shape)
    $got = $hit -contains $Names.ExactPatient
    if ($t.Exact -and -not $got) { Add-Result 2 "Exact match, $($t.What)" WARN 'not found yet: is the list uploaded and indexed?' }
    else { Test-Rule 2 "Exact match, $($t.What): $(if ($t.Exact) { 'found' } else { 'ignored' })" ($got -eq $t.Exact) }
}

# ── Step 4 · The labels (fixed rule) ─────────────────────────────────────────
$trial = Get-OrNull { Get-Label -Identity $Names.Trial }
Test-Rule 4 'The trial label exists' $trial
if ($trial) {
    Test-Rule 4 'It marks the page' (Get-LabelAction $trial 'applycontentmarking')
    $enc = Get-LabelAction $trial 'encrypt'
    $rights = @(if ($enc -and $enc['rightsdefinitions']) { $enc['rightsdefinitions'] | ConvertFrom-Json | ForEach-Object { $_ } })
    $con = @($rights | Where-Object { $_.Identity -eq $co.ContractorMail })
    $others = @($rights | Where-Object { $_.Identity -notin $co.ContractorMail, $co.ClinicalMail })
    $conRights = @("$($con.Rights)" -split '[,\s]+' | Where-Object { $_ })
    $copy = @($conRights | Where-Object { $_ -in 'EXTRACT', 'OWNER' })
    Test-Rule 4 'It locks the file, and Copilot cannot summarise it for a contractor' ($enc -and $con.Count -eq 1 -and $conRights -contains 'VIEW' -and -not $copy -and -not $others) $(
        if (-not $enc) { 'no encryption: marking only' } elseif ($copy) { "contractors hold $($copy -join ', ')" }
        elseif ($others) { 'somebody else has rights too' } else { "contractors: $($conRights -join ', ')" })
}
$box = Get-OrNull { Get-Label -Identity $Names.Container }
Test-Rule 4 'The site label exists, for sites and groups' ($box -and "$($box.ContentType)" -match 'Site' -and "$($box.ContentType)" -match 'UnifiedGroup') $(if ($box) { "id $($box.Guid)" })

# ── Step 5 · Publishing ──────────────────────────────────────────────────────
$pol = Get-OrNull { Get-LabelPolicy -Identity $Names.LabelPolicy }
Test-Rule 5 'The label policy publishes all three labels' ($pol -and @($pol.Labels).Count -eq 3) "$(@($pol.Labels).Count) labels"
Add-Result 5 'The trial site carries the site label' MANUAL 'SharePoint admin center > Active sites, or the site header'

# ── Step 6 · Auto-labelling ──────────────────────────────────────────────────
$auto = Get-OrNull { Get-AutoSensitivityLabelPolicy -Identity $Names.AutoPolicy }
Test-Rule 6 'The auto-labelling policy exists' $auto $(if ($auto) { "mode $($auto.Mode)" })
if ($auto) {
    $where = @($auto.SharePointLocation | ForEach-Object { if ($_.Name) { $_.Name } else { "$_" } })
    Test-Rule 6 'It covers the trial site and nothing else' ($where.Count -eq 1 -and $where[0].TrimEnd('/') -eq $co.SiteUrl.TrimEnd('/')) "$($where.Count) location(s)"
    if ("$($auto.Mode)" -ne 'Enable') { Add-Result 6 'It labels files for real' WARN 'simulation: it labels nothing yet' }
}
Test-Rule 6 'It has its rule' (Get-OrNull { Get-AutoSensitivityLabelRule -Identity $Names.AutoRule })

Add-Result 7 'Trainable classifier, Data explorer and Content explorer' MANUAL 'guide Step 7 (portal only)'
Add-Result 8 'Old file shares: the scanner' MANUAL 'guide Step 8, scripts/scanner'
Add-Result 9 'OCR and Defender for Cloud Apps' MANUAL 'guide Step 9 (portal only)'

$colour = @{ PASS = 'Green'; FAIL = 'Red'; WARN = 'Yellow'; MANUAL = 'Cyan' }
foreach ($r in $results | Group-Object Step | Sort-Object { [int]$_.Name } | ForEach-Object { $_.Group }) {
    Write-Host ("Step {0,-2} {1,-6} {2}{3}" -f $r.Step, $r.Status, $r.Check, $(if ($r.Detail) { "  ($($r.Detail))" })) -ForegroundColor $colour[$r.Status] }
$n = @{}; foreach ($k in 'PASS', 'FAIL', 'WARN', 'MANUAL') { $n[$k] = @($results | Where-Object Status -eq $k).Count }
Write-Host ("`n{0} PASS · {1} FAIL · {2} WARN · {3} MANUAL" -f $n.PASS, $n.FAIL, $n.WARN, $n.MANUAL)
if ($n.FAIL -gt 0) { exit 1 }
