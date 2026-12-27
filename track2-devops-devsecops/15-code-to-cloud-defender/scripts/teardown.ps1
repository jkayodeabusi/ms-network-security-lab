<#
.SYNOPSIS
    T2·15 · turns the paid plan off, deletes the resource group and the GitHub connector, stops the scans, then reads back.
.DESCRIPTION
    Permanent, and asked for (or -Force). Only this lab's tagged resource group is touched. The plan goes back to free.
    The repos and teams stay: they cost nothing. Run it twice if you like.
    BY HAND: the GitHub app "Microsoft Security DevOps" stays installed until you remove it: GitHub org > Settings > GitHub Apps.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $Force, [switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $org = $cfg.Org; if ($Force) { $ConfirmPreference = 'None' }
$sub = "/subscriptions/$($cfg.SubscriptionId)"; $plan = "$sub/providers/Microsoft.Security/pricings/CloudPosture?api-version=2024-01-01"
if ((Invoke-Arm $plan).properties.pricingTier -eq 'Standard' -and $PSCmdlet.ShouldProcess('Defender CSPM', 'turn off')) { $null = Invoke-Arm $plan -Method put -Body @{ properties = @{ pricingTier = 'Free' } }; Write-Ok 'Defender CSPM is off' }
if (Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup)) {
    if ((Invoke-Az @('group', 'show', '-n', $cfg.ResourceGroup)).tags.lab -ne $cfg.Topic) { throw "$($cfg.ResourceGroup) doesn't carry the lab tag. Nothing was deleted." }
    if ($PSCmdlet.ShouldProcess("$($cfg.ResourceGroup): registry, two apps, identities, and the GitHub connector if it lives there", 'DELETE (cannot be undone)')) { $null = Invoke-Az @('group', 'delete', '-n', $cfg.ResourceGroup, '--yes'); Write-Ok "deleted $($cfg.ResourceGroup)" }
} else { Write-Note "$($cfg.ResourceGroup) is already gone" }
if ($WhatIfPreference) { return }
foreach ($r in $cfg.Repos) {
    if ((Invoke-GhApi -Path "repos/$org/$r/code-scanning/default-setup").state -eq 'configured') { $null = Invoke-GhApi -Method PATCH -Path "repos/$org/$r/code-scanning/default-setup" -Body @{ state = 'not-configured' } }
    if ($cfg.Ships -contains $r) { $null = Invoke-Native { & gh variable delete REGISTRY -R "$org/$r" } }   # the build has nowhere to go now, so it skips itself
}
$left = @((Invoke-Arm "$sub/providers/Microsoft.Security/securityConnectors?api-version=2024-08-01-preview").value | Where-Object { $_ })
Write-Host "`nRead back: resource group exists = $(Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup)); Defender CSPM = $((Invoke-Arm $plan).properties.pricingTier); connectors left = $($left.Count)"
Write-Host ' The free repos and teams stay.'
