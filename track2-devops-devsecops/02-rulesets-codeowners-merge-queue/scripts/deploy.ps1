<#
.SYNOPSIS
    T2·02 Step 1 · creates two teams and the payments repo with an honest history: first the bug, then the security fix.
.DESCRIPTION
    No rulesets yet: break-it.ps1 -Phase Before needs an unprotected main. Refuses to run again once main is protected.
    Needs: gh with scopes repo, workflow, admin:org.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow', 'admin:org')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$org = $cfg.Org; $repo = "$org/$($cfg.Repo)"; $src = Join-Path (Split-Path -Parent $PSScriptRoot) 'repos'

if (Get-LabRepo -Org $org -Name $cfg.Repo -Topic $cfg.Topic) {
    if (@(Invoke-GhApi -Path "repos/$repo/rulesets" | ForEach-Object { $_ })) { throw "$repo already has rulesets, so a direct push would be refused. That's the lab working. Run teardown.ps1 to start again." }
}

Write-Step '1' "Teams and repo $repo"
foreach ($t in $cfg.OwnersTeam, $cfg.DevelopersTeam) {
    if (Invoke-GhApi -Path "orgs/$org/teams/$t" -AllowNotFound) { Write-Note "team $t exists"; continue }
    if ($PSCmdlet.ShouldProcess("$org/$t", 'create team')) {
        $null = Invoke-GhApi -Method POST -Path "orgs/$org/teams" -Body @{ name = $t; privacy = 'closed'; description = "$($cfg.Topic) (safe to delete)" }
        Write-Ok "team $t"
    }
}

# CODEOWNERS has no extension, so Publish-LabRepo's own __ORG__ replacement skips it
$setOwners = { $f = Join-Path $PWD '.github/CODEOWNERS'; [IO.File]::WriteAllText($f, [IO.File]::ReadAllText($f).Replace('__ORG__', $cfg.Org)) }
$oldCode = { & $setOwners; Copy-Item (Join-Path $src '_before-fix/src/payout.js') (Join-Path $PWD 'src/payout.js') -Force }
$pub = @{ Org = $org; Name = $cfg.Repo; SourceDir = (Join-Path $src 'payments'); Topic = $cfg.Topic; Visibility = $cfg.Visibility }
$null = Publish-LabRepo @pub -Message 'Daily payout limit' -BeforeCommit $oldCode
$fix = Publish-LabRepo @pub -Message 'SECURITY: refuse negative payouts' -BeforeCommit $setOwners
if ($WhatIfPreference) { return }

foreach ($t in $cfg.OwnersTeam, $cfg.DevelopersTeam) {   # code owners need write access, or GitHub ignores the line
    $null = Invoke-GhApi -Method PUT -Path "orgs/$org/teams/$t/repos/$repo" -Body @{ permission = 'push' }
}
$errs = @((Invoke-GhApi -Path "repos/$repo/codeowners/errors").errors)
if ($errs) { $errs | ForEach-Object { Write-Warning "CODEOWNERS line $($_.line): $($_.kind)" } } else { Write-Ok 'CODEOWNERS has no errors' }
@{ fix = $fix; deployed = (Get-Date).ToString('o') } | ConvertTo-Json | Set-Content -Path (Join-Path $cfg.StateDir 'deploy.json') -Encoding UTF8
Write-Host "`nNext: ./break-it.ps1 -Phase Before   (then ./apply-rulesets.ps1)"
