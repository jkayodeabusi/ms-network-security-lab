<#
.SYNOPSIS
    T2·15 Step 2 · Defender for Cloud: the paid plan (Defender CSPM) and the GitHub connector.
.DESCRIPTION
    Without a switch: shows what is on. Changes nothing.
    -EnablePlan : turns on Defender CSPM. FREE FOR 30 DAYS, THEN BILLED BY ITSELF, for each billable resource (two running container apps = one).
                  It asks first. Turn it off again with -DisablePlan, or teardown.ps1.
    The connector: PORTAL ONLY the first time, because you sign in to GitHub and install the app there. See guide G2.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([switch] $EnablePlan, [switch] $DisablePlan)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot; $null = Assert-AzLab -Config $cfg
$plan = "/subscriptions/$($cfg.SubscriptionId)/providers/Microsoft.Security/pricings/CloudPosture?api-version=2024-01-01"
if ($EnablePlan -and $PSCmdlet.ShouldProcess('Defender CSPM', 'TURN ON. Free for 30 days, then billed')) {
    # Azure turns ON every part you don't name, and may answer with an error although the plan did start (both seen live 2026-12-24). So: start, read back, then name every part.
    if ((Invoke-Arm $plan).properties.pricingTier -ne 'Standard') { try { $null = Invoke-Arm $plan -Method put -Body @{ properties = @{ pricingTier = 'Standard' } } } catch { Write-Warning "Azure answered: $($_.Exception.Message)" } }
    $now = (Invoke-Arm $plan).properties; if ($now.pricingTier -ne 'Standard') { throw 'Defender CSPM did not start. Read the warning above.' }
    $null = Invoke-Arm $plan -Method put -Body @{ properties = @{ pricingTier = 'Standard'; extensions = @($now.extensions | ForEach-Object { @{ name = $_.name; isEnabled = $(if ($cfg.PlanParts -contains $_.name) { 'True' } else { 'False' }) } }) } }
}
if ($DisablePlan -and $PSCmdlet.ShouldProcess('Defender CSPM', 'turn off')) { $null = Invoke-Arm $plan -Method put -Body @{ properties = @{ pricingTier = 'Free' } } }

Write-Step '2' 'Defender for Cloud'
$p = (Invoke-Arm $plan).properties
Write-Host "  Defender CSPM: $(if ($p.pricingTier -eq 'Standard') { "ON. Free time left: $($p.freeTrialRemainingTime)" } else { 'off. Only the free part is on' })"
foreach ($e in @($p.extensions | Where-Object { $_ })) { Write-Host ("    {0,-44} {1}" -f $e.name, $(if ($e.isEnabled -eq 'True') { 'on' } else { 'off' })) }
$c = @((Invoke-Arm "/subscriptions/$($cfg.SubscriptionId)/providers/Microsoft.Security/securityConnectors?api-version=2024-08-01-preview").value | Where-Object { $_.properties.environmentName -eq 'GitHub' })
if (-not $c) { Write-Host '  GitHub connector: none yet. Guide G2 shows the clicks.'; return }
foreach ($x in $c) {
    $d = (Invoke-Arm "$($x.id)/devops/default?api-version=2024-04-01" -AllowNotFound).properties
    Write-Host "  GitHub connector: $($x.name). New orgs join by themselves: $($d.autoDiscovery). State: $($d.provisioningState)"
    $o = @((Invoke-Arm "$($x.id)/devops/default/gitHubOwners?api-version=2024-04-01" -AllowNotFound).value | Where-Object { $_ }); Write-Host "    organizations: $($o.Count)"
    foreach ($w in $o) { $r = @((Invoke-Arm "$($w.id)/repos?api-version=2024-04-01" -AllowNotFound).value | Where-Object { $_ }); Write-Host "    repos it knows: $($r.Count). Of this lab: $((@($r.name | Where-Object { $cfg.Repos -contains $_ }) -join ', '))" }
}
