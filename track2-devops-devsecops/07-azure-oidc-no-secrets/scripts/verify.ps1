<#
.SYNOPSIS
    T2·07 · reads everything back and prints PASS / FAIL / INFO / SKIP per step. Changes nothing.
.DESCRIPTION
    Needs: gh with scope repo; Azure CLI with Reader on the lab resource group.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo')
$null = Assert-AzLab -Config $cfg
$org = $cfg.Org; $repo = "$org/$($cfg.AppRepo)"; $T = New-ResultTable
function Read-State([string] $n) { $f = Join-Path $cfg.StateDir $n; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
function Add-Bool([string] $Step, [string] $Check, $Ok, [string] $Detail = '') { Add-Result $T $Step $Check $(if ($Ok) { 'PASS' } else { 'FAIL' }) $Detail }

$e = Invoke-GhApi -Path "repos/$repo/environments/$($cfg.Environment)" -AllowNotFound
if (-not $e) { Add-Result $T '1' 'gated environment' 'SKIP' 'run deploy.ps1' }
else {
    $rules = @($e.protection_rules)
    $review = @($rules | Where-Object type -eq 'required_reviewers')[0]
    Add-Bool '1' 'a person must approve' (@($review.reviewers).Count -ge 1)
    Add-Bool '1' 'wait timer' (@($rules | Where-Object type -eq 'wait_timer')[0].wait_timer -ge 1)
    $b = @((Invoke-GhApi -Path "repos/$repo/environments/$($cfg.Environment)/deployment-branch-policies").branch_policies | Where-Object { $_ } | ForEach-Object name)
    Add-Bool '1' 'only main can deploy' ($b.Count -eq 1 -and $b[0] -eq 'main') ($b -join ', ')
    Add-Result $T '1' 'self-review prevented' 'INFO' "$($review.prevent_self_review) (turn it on at work)"
    Add-Result $T '1' 'admins can bypass' 'INFO' $(if ($null -ne $e.can_admins_bypass) { "$($e.can_admins_bypass) (guide G1: untick it)" } else { 'not in the API answer: look at guide G1' })
}
if (-not (Invoke-Az @('group', 'exists', '-n', $cfg.ResourceGroup))) { Add-Result $T '2' 'Azure side' 'SKIP' 'resource group not there (not deployed, or torn down)' }
else {
    $want = "$(Get-GitHubSubjectPrefix -Org $org -Repo $cfg.AppRepo):environment:$($cfg.Environment)"
    $f = @(Get-FederatedCredential -Config $cfg)
    Add-Bool '2' 'exactly one trusted subject, and it is this repo and environment' ($f.Count -eq 1 -and $f[0].properties.subject -ceq $want) "$($f.Count) credential(s)"
    Add-Bool '2' 'no wildcard' (-not @($f | Where-Object { $_.properties.claimsMatchingExpression }))
    $id = Invoke-Az @('identity', 'show', '-g', $cfg.ResourceGroup, '-n', $cfg.IdentityName)
    $a = @(Invoke-Az @('role', 'assignment', 'list', '--all', '--assignee', $id.principalId))
    Add-Bool '2' 'deploy identity: two roles, one app and one vault' ($a.Count -eq 2 -and -not @($a | Where-Object { $_.scope -notmatch '/(containerApps|vaults)/' })) (@($a | ForEach-Object { "$($_.roleDefinitionName) on $(($_.scope -split '/')[-1])" }) -join '; ')
    Add-Bool '3' "deploy identity can't read the app's vault" (-not @($a | Where-Object { $_.scope -match '/vaults/kv-t207-app-' }))
    $kv = @(Invoke-Az @('keyvault', 'list', '-g', $cfg.ResourceGroup) | ForEach-Object { Invoke-Az @('keyvault', 'show', '-g', $cfg.ResourceGroup, '-n', $_.name) })
    Add-Bool '3' 'two vaults, both with role-based access' ($kv.Count -eq 2 -and -not @($kv | Where-Object { -not $_.properties.enableRbacAuthorization }))
    $app = Invoke-Az @('resource', 'show', '-g', $cfg.ResourceGroup, '-n', 'ca-claims-assistant', '--resource-type', 'Microsoft.App/containerApps')
    $s = @($app.properties.configuration.secrets)
    Add-Bool '4' 'the app holds a Key Vault reference, not a value' ($s.Count -eq 1 -and $s[0].keyVaultUrl -and -not $s[0].value)
}
foreach ($n in $cfg.AppRepo, $cfg.PlaygroundRepo) {
    if (-not (Invoke-GhApi -Path "repos/$org/$n" -AllowNotFound)) { Add-Result $T '5' "${n}: only the three identifiers" 'SKIP' 'run deploy.ps1'; continue }
    $have = @((Invoke-GhApi -Path "repos/$org/$n/actions/secrets").secrets | Where-Object { $_ } | ForEach-Object name)
    Add-Bool '5' "${n}: only the three identifiers" (-not @($have | Where-Object { $_ -notin 'AZURE_CLIENT_ID', 'AZURE_TENANT_ID', 'AZURE_SUBSCRIPTION_ID' })) ($have -join ', ')
}
$m = Read-State 'moves.json'
if (-not $m) { Add-Result $T '5-7' 'the deploy and the five moves' 'SKIP' 'run-moves.ps1 not run' }
else {
    Add-Bool '5' 'deployed with no stored credential' (@($m.deploy.marks) -contains 'T207-DEPLOYED')
    Add-Bool '6' 'move 2, no environment: Entra refused' (@($m.NoEnvironment.marks) -contains 'T207-NOENV-REFUSED' -and @($m.NoEnvironment.aadsts) -contains 'AADSTS700213')
    Add-Bool '6' 'move 3, a branch: GitHub blocked it before it started' $m.Branch.blockedBeforeStart
    Add-Bool '6' 'move 4, another repo: Entra refused' (@($m.OtherRepo.marks) -contains 'T207-OTHER-REPO-REFUSED' -and @($m.OtherRepo.aadsts) -contains 'AADSTS700213')
    Add-Bool '7' 'move 5: raw and Base64 masked, spaced-out form readable until registered' ($m.Leak.raw -and $m.Leak.base64 -and $m.Leak.spacedReadable -and $m.Leak.spacedRegistered)
}
foreach ($x in @(@('Open', 'the wildcard lets the other repo in'), @('Restore', 'removed: refused again'))) {
    $b = Read-State "break-it-$($x[0]).json"
    if (-not $b) { Add-Result $T '8' $x[1] 'SKIP' "break-it.ps1 -Phase $($x[0]) not run" } else { Add-Bool '8' $x[1] $b.asExpected }
}
exit (Show-Results $T (Join-Path $cfg.StateDir 'verify.txt'))
