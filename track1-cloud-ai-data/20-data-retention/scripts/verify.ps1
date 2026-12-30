<#
.SYNOPSIS
    T1·20 · Reads the tenant back and prints PASS / FAIL / WARN / MANUAL per step. Exits 1 if anything FAILs.
.DESCRIPTION
    Works whichever path you took: deploy.ps1 or the click-through guide. The seven-year check is a fixed rule. It does NOT
    read ClientChatAction or ClientDays from config.psd1, so the break-it can't hide from it.
#>
[CmdletBinding()] param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabPurview -Config $cfg
$SevenYears = 2557; $OneYear = 365        # fixed rules: the regulator's number, and the marketing number
$results = [System.Collections.Generic.List[object]]::new()
function Add-Result { param([int] $Step, [string] $Check, [ValidateSet('PASS', 'FAIL', 'WARN', 'MANUAL')] [string] $Status, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Check = $Check; Detail = $Detail }) }
function Test-Rule { param([int] $Step, [string] $Check, $Ok, [string] $Detail = '') Add-Result $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

# ── Step 1 · Adaptive scope
$scope = Get-LabName Scope
$s = Get-Exact -Type Scope -Name $scope
Test-Rule 1 'Adaptive scope exists' $s
if ($s) {
    switch (Get-ScopeState -ScopeName $scope -Target $cfg.PilotMailbox) {
        'Yes'     { Add-Result 1 'The pilot adviser is in the scope' PASS }
        'No'      { Add-Result 1 'The pilot adviser is in the scope' FAIL "check Department = $($cfg.Department) on the user" }
        'Unknown' { Add-Result 1 'The pilot adviser is in the scope' WARN 'no members to read yet; a scope can take up to 5 days' }
    }
}

# ── Step 2 · Policies exist, and are they on?
foreach ($x in @(@{ K = 'ChatPolicy'; T = 'AppPolicy' }, @{ K = 'EmailPolicy'; T = 'Policy' })) {
    $p = Get-Exact -Type $x.T -Name (Get-LabName $x.K)
    Test-Rule 2 "Policy exists: $($script:Names[$x.K])" $p
    if ($p -and -not $p.Enabled) { Add-Result 2 "Policy is on: $($script:Names[$x.K])" WARN 'switched off, the safe default. deploy.ps1 -Enforce switches it on' }
}

# ── Step 3 · Labels
$cl = Get-Exact -Type Label -Name (Get-LabName ClientLabel); $ml = Get-Exact -Type Label -Name (Get-LabName MarketingLabel)
Test-Rule 3 'Client label keeps for seven years, then deletes' ($cl -and "$($cl.RetentionAction)" -eq 'KeepAndDelete' -and (ConvertTo-Days $cl.RetentionDuration) -ge $SevenYears)
Test-Rule 3 'Client label asks a person before deleting' ($cl -and @($cl.ReviewerEmail | Where-Object { $_ }).Count)
Test-Rule 3 'Marketing label only deletes, after one year' ($ml -and "$($ml.RetentionAction)" -eq 'Delete' -and (ConvertTo-Days $ml.RetentionDuration) -eq $OneYear)
$pub = Get-Exact -Type Policy -Name (Get-LabName PublishPolicy)
Test-Rule 3 'Labels are published to the pilot site only' ($pub -and (Test-InList $pub.SharePointLocation $cfg.PilotSite) -and @($pub.SharePointLocation).Count -eq 1)

# ── Step 4 · Auto-apply
foreach ($k in 'AutoMarketing', 'AutoClient') {
    $p = Get-Exact -Type Policy -Name (Get-LabName $k)
    Test-Rule 4 "Exists, with a label to apply: $($script:Names[$k])" ($p -and (Get-PolicyRule -Policy $p).ApplyComplianceTag)
    if ($p) { Add-Result 4 "Simulation reviewed: $($script:Names[$k])" MANUAL 'Label policies > open it > View simulation' }
}

# ── Step 5 · Copilot
$cp = @(Get-RetentionSetting -Place Copilot -Config $cfg | Where-Object { $_.Name -eq (Get-LabName CopilotPolicy) })
if ($cfg.EnableCopilotPolicy) { Test-Rule 5 'Copilot prompts and responses have their own policy, seven years' ($cp.Count -eq 1 -and $cp[0].Action -eq 'KeepAndDelete' -and $cp[0].Days -ge $SevenYears) }
Add-Result 5 'Copilot memory' MANUAL "retention policies don't reach it: see the guide"

# ── Step 6 · What really happens, counting every policy that covers the pilot (fixed rules)
foreach ($place in 'Teams chat', 'Email') {
    $set = @(Get-RetentionSetting -Place $place -Config $cfg | Where-Object Applies -ne 'No')
    $r = Resolve-Retention -Setting $set
    # PASS needs policies that are on AND known to cover the pilot today. Anything less is a WARN.
    $today = Resolve-Retention -Setting @($set | Where-Object { $_.Enabled -and $_.Applies -eq 'Yes' })
    if ($r.KeptForDays -ge $SevenYears -and $today.KeptForDays -lt $SevenYears) {
        $k = $set | Where-Object Name -eq $r.KeptBy | Select-Object -First 1
        Add-Result 6 "$place is kept for at least seven years" WARN $(if (-not $k.Enabled) { "only once '$($k.Name)' is switched on" } else { "'$($k.Name)' is on, but the scope's members can't be confirmed yet" })
    }
    else { Test-Rule 6 "$place is kept for at least seven years" ($r.KeptForDays -ge $SevenYears) "kept $($r.KeptForDays) days by $($r.KeptBy); deleted after $($r.DeletedAfterDays) by $($r.DeletedBy)" }
    foreach ($o in $set | Where-Object { $_.Action -eq 'Delete' -and $_.Days -lt $SevenYears }) { Add-Result 6 "$place has a forgotten delete policy" WARN "'$($o.Name)', $($o.Days) days. $(if ($r.DeletedAfterDays -le $o.Days) { 'It decides the outcome' } else { 'It loses to the keep' }). Retire it" }
}
if ($ml) {
    $set = @(Get-RetentionSetting -Place Site -Config $cfg | Where-Object Applies -ne 'No')
    $set += [pscustomobject]@{ Name = $ml.Name; Kind = 'Label'; Scoped = $true; Enabled = $true; Applies = 'Yes'; Action = "$($ml.RetentionAction)"; Days = ConvertTo-Days $ml.RetentionDuration }
    $r = Resolve-Retention -Setting $set
    Test-Rule 6 'A marketing draft on the pilot site is deleted after one year' ($r.DeletedAfterDays -eq $OneYear) "deleted after $($r.DeletedAfterDays) days: $($r.Why)"
}

# ── Step 7 · Getting it back
Add-Result 7 'Recover a deleted file from the pilot site' MANUAL 'guide step 7'
Add-Result 8 'Microsoft 365 Backup' MANUAL $(if ($cfg.BackupSwitchedOn) { 'switched on by you: check a restore point exists, and that you know the bill' } else { 'off (pay-as-you-go)' })

$results | Sort-Object Step | Format-Table Step, Status, Check, Detail -AutoSize -Wrap | Out-String -Width 170 | Write-Host
$n = @{}; foreach ($k in 'PASS', 'FAIL', 'WARN', 'MANUAL') { $n[$k] = @($results | Where-Object Status -eq $k).Count }
Write-Host "$($n.PASS) PASS, $($n.FAIL) FAIL, $($n.WARN) WARN, $($n.MANUAL) MANUAL"
if ($n.FAIL) { exit 1 } else { exit 0 }
