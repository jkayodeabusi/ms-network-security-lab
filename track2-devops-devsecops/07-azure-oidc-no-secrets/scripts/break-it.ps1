<#
.SYNOPSIS
    T2·07 Step 8 · trusts every repo in the org (Open), or removes that trust again (Restore). Then replays move 4.
.DESCRIPTION
    While Open, ANY repo in your org can deploy to this lab's resource group. Test org only, and run Restore right after.
    Flexible federated credentials are a preview (facts E5). Azure needs a few minutes to notice a change, so each phase
    tries again for up to about ten minutes. Needs: gh with repo, workflow. Azure CLI signed in as in deploy.ps1.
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
$root = Split-Path -Parent $PSScriptRoot; $name = 'break-it-org-wide'

Write-Step '8' "Break it: $Phase"
if ($Phase -eq 'Open') {
    $prefix = Get-GitHubSubjectPrefix -Org $cfg.Org -Repo $cfg.AppRepo
    $orgPrefix = $prefix.Substring(0, $prefix.IndexOf('/') + 1)
    $owner = (Invoke-GhApi -Path "repos/$($cfg.Org)/$($cfg.AppRepo)").owner.id
    if (-not $PSCmdlet.ShouldProcess($cfg.IdentityName, "trust EVERY repository in the org ($orgPrefix*)")) { return }
    $paramFile = Join-Path $cfg.StateDir 'break-it.parameters.json'
    New-ParameterFile -Path $paramFile -Values @{ identityName = $cfg.IdentityName; orgSubjectPrefix = $orgPrefix; ownerId = "$owner" }
    $null = Invoke-Az @('deployment', 'group', 'create', '--name', 't207-break-it', '--resource-group', $cfg.ResourceGroup, '--template-file', (Join-Path $root 'bicep\break-it.bicep'), '--parameters', "@$paramFile")
    Write-Ok "credential $name added"; $want = 'T207-OTHER-REPO-GOT-IN'
} else {
    if (-not $PSCmdlet.ShouldProcess("$($cfg.IdentityName) / $name", 'delete the org-wide credential')) { return }
    if (@(Get-FederatedCredential -Config $cfg | Where-Object name -eq $name).Count) {
        $u = "https://management.azure.com/subscriptions/$($cfg.SubscriptionId)/resourceGroups/$($cfg.ResourceGroup)/providers/Microsoft.ManagedIdentity/userAssignedIdentities/$($cfg.IdentityName)/federatedIdentityCredentials/${name}?api-version=$script:FicApi"
        $null = Invoke-Az @('rest', '--method', 'delete', '--url', $u)
    }
    if (@(Get-FederatedCredential -Config $cfg | Where-Object name -eq $name).Count) { throw "$name is still there. Delete it in the portal: the identity > Federated credentials." }
    Write-Ok "credential $name is gone"; $want = 'T207-OTHER-REPO-REFUSED'
}
for ($i = 1; $i -le 8; $i++) {
    $r = Start-LabRun -Repo "$($cfg.Org)/$($cfg.PlaygroundRepo)" -Workflow 'attack-other-repo.yml'
    $right = $r.marks -contains $want -and ($Phase -eq 'Open' -or $r.aadsts -contains 'AADSTS700213')
    Write-Note "try ${i}: $($r.marks -join ', ') $($r.aadsts -join ' ')"
    if ($right) { break }
    Start-Sleep -Seconds 45
}
[ordered]@{ ran = (Get-Date).ToString('o'); phase = $Phase; tries = $i; asExpected = [bool]$right; marks = $r.marks; aadsts = $r.aadsts } |
    ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir "break-it-$Phase.json") -Encoding UTF8
if (-not $right) { throw "Expected $want and didn't get it. If this was Open, run -Phase Restore now." }
Write-Ok $want
if ($Phase -eq 'Open') { Write-Host "`nThe door is OPEN. Take your screenshots, then: ./break-it.ps1 -Phase Restore" -ForegroundColor Yellow }
