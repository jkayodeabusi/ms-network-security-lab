<#
.SYNOPSIS
    T2·08 Step 9 · removes one app setting (Open), swaps in a broken build, then heals production and puts it back (Restore).
.DESCRIPTION
    Open makes this lab's checkout answer 500 until you run Restore. Lab app only.
    Needs: gh with repo, workflow. Azure CLI signed in as in deploy.ps1.
.EXAMPLE
    ./break-it.ps1 -Phase Open
    ./break-it.ps1 -Phase Restore
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidateSet('Open', 'Restore')] [string] $Phase, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$null = Assert-AzLab -Config $cfg
$o = Get-LabOutput -Config $cfg; $repo = "$($cfg.Org)/$($cfg.Repo)"; $name = 'WEBSITE_SWAP_WARMUP_PING_STATUSES'
$app = @('-g', $cfg.ResourceGroup, '-n', $o.appName); $slots = @(@(), @('--slot', 'staging'))

Write-Step '9' "Break it: $Phase"
if (-not $PSCmdlet.ShouldProcess($o.appName, $(if ($Phase -eq 'Open') { "remove $name, then put a BROKEN build in production" } else { "swap the good build back, then set $name = 200" }))) { return }
if ($Phase -eq 'Open') {
    if ((Get-SlotVersion $o.productionHost) -ne '2') { throw 'Production should run version 2 first: ./run-releases.ps1' }
    foreach ($s in $slots) { $null = Invoke-Az (@('webapp', 'config', 'appsettings', 'delete') + $app + $s + @('--setting-names', $name)) }
    Write-Ok "$name is gone from both slots"; $want = 'T208-BAD-BUILD-LIVE'
} else {
    if ((Get-SlotVersion $o.productionHost) -eq '3') {
        $null = Invoke-Az (@('webapp', 'deployment', 'slot', 'swap') + $app + @('--slot', 'staging', '--target-slot', 'production'))
        Write-Ok "production is back on version $(Get-SlotVersion $o.productionHost). The good build was waiting in staging"
    }
    foreach ($s in $slots) { $null = Invoke-Az (@('webapp', 'config', 'appsettings', 'set') + $app + $s + @('--settings', "$name=200")) }
    Write-Ok "$name = 200 on both slots"; $want = 'T208-SWAP-REFUSED'
}
Start-Sleep -Seconds 60   # a settings change restarts the app
$x = Start-LabRun -Repo $repo -Workflow 'panic-swap.yml'
Write-Note "$($x.marks -join ', ') $($x.notes -join ' ')"
$ok = $x.marks -contains $want
[ordered]@{ ran = (Get-Date).ToString('o'); phase = $Phase; asExpected = $ok; marks = $x.marks; notes = $x.notes; productionVersion = (Get-SlotVersion $o.productionHost) } |
    ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir "break-it-$Phase.json") -Encoding UTF8
if (-not $ok) { throw "Expected $want and didn't get it. If this was Open, run -Phase Restore now." }
Write-Ok $want
if ($Phase -eq 'Open') { Write-Host "`nCheckout is DOWN. Take your screenshots, then: ./break-it.ps1 -Phase Restore" -ForegroundColor Yellow }
