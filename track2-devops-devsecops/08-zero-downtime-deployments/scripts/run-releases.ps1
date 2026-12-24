<#
.SYNOPSIS
    T2·08 Steps 3 to 7 · five releases of the same app, a rollout, a refused contract and a refused delete.
.DESCRIPTION
    While version 2 is swapped in, this machine asks production for a checkout twice a second and counts every failure.
    Needs: gh with repo, workflow. Azure CLI signed in as in deploy.ps1. About 20 to 30 minutes, nearly all of it waiting.
#>
[CmdletBinding()]
param([ValidateSet('All', 'Baseline', 'AppFirst', 'InOrder', 'Rollout', 'Contract', 'Stack')] [string] $Only = 'All', [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$null = Assert-AzLab -Config $cfg
$repo = "$($cfg.Org)/$($cfg.Repo)"; $o = Get-LabOutput -Config $cfg
$file = Join-Path $cfg.StateDir 'releases.json'; $R = [ordered]@{}
if (Test-Path $file) { (Get-Content $file -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $R[$_.Name] = $_.Value } }
function Save([string] $Name, $Value) { $R[$Name] = $Value; $R['ran'] = (Get-Date).ToString('o'); $R | ConvertTo-Json -Depth 6 | Set-Content -Path $file -Encoding UTF8 }
function Want([string] $Name) { $Only -in 'All', $Name }
function Show($Run) { Write-Note "$($Run.conclusion): $($Run.marks -join ', ')"; $Run.notes | ForEach-Object { Write-Note $_ } }

if (Want 'Baseline') {
    Write-Step '3' 'Version 1 is live: the old code and the old column'
    $x = Start-LabRun -Repo $repo -Workflow 'release.yml' -Inputs @{ version = '1'; migrate = 'false' }; Show $x; Save 'baseline' $x
    if ($x.marks -notcontains 'T208-LIVE-V1') { throw 'Version 1 did not go live, so the rest would prove nothing. Open the run on GitHub.' }
}
if (Want 'AppFirst') {
    Write-Step '4' 'The incident, replayed behind a gate: version 2 without its database change'
    $x = Start-LabRun -Repo $repo -Workflow 'release.yml' -Inputs @{ version = '2'; migrate = 'false' }; Show $x
    $x | Add-Member productionVersion (Get-SlotVersion $o.productionHost); Write-Note "production still runs version $($x.productionVersion)"; Save 'appFirst' $x
}
if (Want 'InOrder') {
    Write-Step '5' 'The right order, with a customer knocking twice a second'
    Remove-Item (Join-Path $cfg.StateDir 'stop') -ErrorAction SilentlyContinue
    $probe = Start-Job -ArgumentList $o.productionHost, (Join-Path $cfg.StateDir 'stop') -ScriptBlock {
        param($h, $stop) [Net.ServicePointManager]::SecurityProtocol = 'Tls12'; $n = 0; $bad = 0; $seen = @{}
        while (-not (Test-Path $stop)) {
            $n++; try { $seen[(Invoke-RestMethod "https://$h/checkout?user=probe" -TimeoutSec 10).version]++ } catch { $bad++ }; Start-Sleep -Milliseconds 500 }
        [pscustomobject]@{ requests = $n; failed = $bad; v1 = [int]$seen['1']; v2 = [int]$seen['2'] }
    }
    try { $x = Start-LabRun -Repo $repo -Workflow 'release.yml' -Inputs @{ version = '2'; migrate = 'true' } }
    finally { $null = New-Item (Join-Path $cfg.StateDir 'stop') -ItemType File -Force; $c = $probe | Wait-Job -Timeout 60 | Receive-Job; $probe | Remove-Job -Force }
    Show $x; $x | Add-Member probe ($c | Select-Object requests, failed, v1, v2)
    Write-Note "customers: $($c.requests) requests, $($c.failed) failed. $($c.v1) got version 1, $($c.v2) got version 2"; Save 'inOrder' $x
    if ($x.marks -notcontains 'T208-LIVE-V2') { throw 'Version 2 did not go live. Open the run on GitHub.' }
}
if (Want 'Rollout') {
    Write-Step '6' 'Deployed is not released: 5%, 50%, then off'
    foreach ($s in @{ n = 'flag5'; percent = '5'; enabled = 'true' }, @{ n = 'flag50'; percent = '50'; enabled = 'true' }, @{ n = 'flagOff'; percent = '50'; enabled = 'false' }) {
        $x = Start-LabRun -Repo $repo -Workflow 'rollout.yml' -Inputs @{ percent = $s.percent; enabled = $s.enabled }; Show $x; Save $s.n $x
        if ($x.conclusion -ne 'success') { throw "The flag did not reach the app at $($s.percent)%. Open the run on GitHub." }
    }
}
if (Want 'Contract') {
    Write-Step '7' 'Remove the old column while version 1 is still one swap away'
    $x = Start-LabRun -Repo $repo -Workflow 'contract.yml'; Show $x; Save 'contract' $x
}
if (Want 'Stack') {
    Write-Step '8' 'You are an Owner. Try to delete the alert rule by hand'
    $said = Invoke-Native { & az monitor metrics alert delete -g $cfg.ResourceGroup -n 'alert-t208-checkout-5xx' --only-show-errors } | Out-String
    $still = $null -ne (Invoke-Az @('monitor', 'metrics', 'alert', 'show', '-g', $cfg.ResourceGroup, '-n', 'alert-t208-checkout-5xx') -AllowNotFound)
    $denied = $said -match 'DenyAssignmentAuthorizationFailed|deny assignment'
    Write-Note $(if ($denied) { 'DenyAssignmentAuthorizationFailed' } else { 'no deny answer: look at state/ and the portal' })
    Save 'stack' ([pscustomobject]@{ denied = [bool]$denied; alertStillThere = $still })
}
Write-Host "`nNext: ./verify.ps1, then break-it.md."
