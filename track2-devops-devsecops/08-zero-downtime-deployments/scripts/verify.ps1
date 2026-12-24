<#
.SYNOPSIS
    T2·08 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
.DESCRIPTION
    Needs: gh with scope repo; Azure CLI with Reader on the lab resource group and the stack.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
$null = Assert-AzLab -Config $cfg
$repo = "$($cfg.Org)/$($cfg.Repo)"; $T = New-ResultTable
function Read-State([string] $n) { $f = Join-Path $cfg.StateDir $n; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

foreach ($n in $cfg.ReleaseEnvironment, $cfg.ContractEnvironment) {
    $e = Invoke-GhApi -Path "repos/$repo/environments/$n" -AllowNotFound
    if (-not $e) { Add-Result $T '1' "environment $n" 'SKIP' 'run deploy.ps1'; continue }
    $b = @((Invoke-GhApi -Path "repos/$repo/environments/$n/deployment-branch-policies").branch_policies | Where-Object { $_ } | ForEach-Object name)
    Add-Bool '1' "${n}: only main" ($b.Count -eq 1 -and $b[0] -eq 'main') ($b -join ', ')
    if ($n -eq $cfg.ContractEnvironment) { Add-Bool '1' "${n}: a person approves" (@($e.protection_rules | Where-Object type -eq 'required_reviewers').Count -eq 1) }
}
$stack = Invoke-Az @('stack', 'sub', 'show', '--name', $cfg.StackName) -AllowNotFound
if (-not $stack) { Add-Result $T '2' 'Azure side' 'SKIP' 'no stack (not deployed, or torn down)' }
else {
    $o = Get-LabOutput -Config $cfg; $app = @('-g', $cfg.ResourceGroup, '-n', $o.appName)
    Add-Bool '2' 'stack blocks deletes and cleans up after itself' ($stack.denySettings.mode -eq 'denyDelete' -and $stack.actionOnUnmanage.resources -eq 'delete') "deny: $($stack.denySettings.mode)"
    Add-Bool '2' 'the resource group is in the stack too' (@($stack.resources | Where-Object { $_.id -like "*/resourceGroups/$($cfg.ResourceGroup)" }).Count -eq 1)
    foreach ($s in @(, @('production')), @(, @('staging', '--slot', 'staging'))) {
        $s = @($s[0]); $extra = @($s | Select-Object -Skip 1)
        $kv = @{}; Invoke-Az (@('webapp', 'config', 'appsettings', 'list') + $app + $extra) | ForEach-Object { $kv[$_.name] = $_.value }
        Add-Bool '3' "$($s[0]): only 200 from /ready counts as warm" ($kv.WEBSITE_SWAP_WARMUP_PING_PATH -eq '/ready' -and $kv.WEBSITE_SWAP_WARMUP_PING_STATUSES -eq '200') "path '$($kv.WEBSITE_SWAP_WARMUP_PING_PATH)' statuses '$($kv.WEBSITE_SWAP_WARMUP_PING_STATUSES)'"
    }
    $store = Invoke-Az @('appconfig', 'show', '-n', $o.flagStoreName, '-g', $cfg.ResourceGroup)
    Add-Bool '5' 'flag store: no access keys' ($store.disableLocalAuth -eq $true)
    Add-Result $T '5' 'versions' 'INFO' "production $(Get-SlotVersion $o.productionHost), staging $(Get-SlotVersion $o.stagingHost)"
}
$r = Read-State 'releases.json'
if (-not $r) { Add-Result $T '3-8' 'the releases' 'SKIP' 'run-releases.ps1 not run' }
else {
    Add-Bool '3' 'version 1 live' (@($r.baseline.marks) -contains 'T208-LIVE-V1')
    Add-Bool '4' 'version 2 without its column: the gate stopped it, production untouched' (@($r.appFirst.marks) -contains 'T208-GATE-STOPPED' -and $r.appFirst.productionVersion -eq '1')
    Add-Bool '5' 'version 2 in the right order: live' (@($r.inOrder.marks) -contains 'T208-LIVE-V2')
    Add-Bool '5' 'no customer request failed during the release' ($r.inOrder.probe.requests -gt 100 -and $r.inOrder.probe.failed -eq 0) "$($r.inOrder.probe.requests) requests, $($r.inOrder.probe.failed) failed"
    Add-Bool '6' 'flag: 5%, 50%, off, with no deploy' (@($r.flag5.marks) -contains 'T208-FLAG-5' -and @($r.flag50.marks) -contains 'T208-FLAG-50' -and @($r.flagOff.marks) -contains 'T208-FLAG-OFF')
    Add-Bool '7' 'old column stays while version 1 is one swap away' (@($r.contract.marks) -contains 'T208-CONTRACT-REFUSED')
    Add-Bool '8' 'an Owner could not delete a managed resource' ($r.stack.denied -and $r.stack.alertStillThere)
}
$open = Read-State 'break-it-Open.json'; $back = Read-State 'break-it-Restore.json'
if (-not $open) { Add-Result $T '9' 'break-it' 'SKIP' 'break-it.ps1 not run' }
else {
    Add-Bool '9' 'without the setting: the broken build went live' $open.asExpected
    Add-Bool '9' 'with it: App Service refused the same swap' $back.asExpected $(if (-not $back) { 'RESTORE IT NOW: break-it.ps1 -Phase Restore' })
}
exit (Show-Results $T -SavePath (Join-Path $cfg.StateDir 'verify.txt'))
