<#
.SYNOPSIS
    T2·14 Steps 1 and 2 · six small repos, who goes first, a security team, and "prevention" on day one.
.DESCRIPTION
    Free: six public repos and four teams in a Free org. The configuration is attached to these six repos only, never to "all".
    Needs: gh with scopes repo, workflow and admin:org, git, Node.js 24. You must be an owner of the TEST org.
.EXAMPLE
    ./deploy.ps1 -WhatIf
    ./deploy.ps1
    ./deploy.ps1 -UpdateCode    # pushes repos\ again to lab repos that exist already
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $UpdateCode, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg -NewRepos; $org = $cfg.Org

Write-Step '1' 'Teams, six repos, and who goes first'
foreach ($t in @($cfg.Teams) + $cfg.SecurityTeam) {
    if (-not (Invoke-GhApi -Path "orgs/$org/teams/$t" -AllowNotFound) -and $PSCmdlet.ShouldProcess("team $t", 'create')) { $null = Invoke-GhApi -Method POST -Path "orgs/$org/teams" -Body @{ name = $t; privacy = 'closed'; description = "$($cfg.Topic) (safe to delete)" }; Write-Ok "team $t" }
}
foreach ($r in $cfg.Repos) {
    if ((Get-LabRepo -Org $org -Name $r -Topic $cfg.Topic) -and -not $UpdateCode) { Write-Note "$r exists already, so its code is left alone"; continue }
    $src = Join-Path ([IO.Path]::GetTempPath()) ('lab-' + [guid]::NewGuid().ToString('N').Substring(0, 8)); $null = New-Item -ItemType Directory $src -WhatIf:$false
    try {
        if ($r -ne $cfg.Handbook) { Copy-Item (Join-Path $LabRoot 'repos\_shared-service\*') $src -Recurse -Force -WhatIf:$false }
        Copy-Item (Join-Path $LabRoot "repos\$r\*") $src -Recurse -Force -WhatIf:$false
        $null = Publish-LabRepo -Org $org -Name $r -SourceDir $src -Topic $cfg.Topic -Visibility public -Message $(if ($UpdateCode) { 'Code update' } else { 'First version' }) -BeforeCommit { $f = Join-Path (Get-Location).Path '.github\CODEOWNERS'; [IO.File]::WriteAllText($f, [IO.File]::ReadAllText($f).Replace('__ORG__', $cfg.Org)) }
    } finally { Remove-Item $src -Recurse -Force -WhatIf:$false }
    if ($PSCmdlet.ShouldProcess("$r", "write access for its team, $(Get-Owner $r)")) { $null = Invoke-GhApi -Method PUT -Path "orgs/$org/teams/$(Get-Owner $r)/repos/$org/$r" -Body @{ permission = 'push' } }
}
if (-not $PSCmdlet.ShouldProcess("$($cfg.SecurityTeam) and six repos", 'give the team the security manager role, attach "brackenfold-1-prevent"')) { return }
$census = foreach ($r in $cfg.Repos) { $x = Invoke-GhApi -Path "repos/$org/$r"
    [ordered]@{ name = $r; team = (Get-Owner $r); language = $(if ($r -eq $cfg.Handbook) { $null } else { 'JavaScript' }); pushed_at = "$($x.pushed_at)"; archived = $x.archived; has_tests = $r -ne $cfg.Handbook; own_scan = [bool](Invoke-GhApi -Path "repos/$org/$r/contents/.github/workflows/codeql.yml" -AllowNotFound); critical = $false } }
Save-State $cfg 'census.json' @($census); Invoke-Tool 'waves.mjs' @((Join-Path $cfg.StateDir 'census.json')) | ForEach-Object { Write-Host $_ }

Write-Step '2' 'A security team, and prevention for everybody'
$role = @((Invoke-GhApi -Path "orgs/$org/organization-roles").roles | Where-Object name -eq 'security_manager')[0]
$null = Invoke-GhApi -Method PUT -Path "orgs/$org/organization-roles/teams/$($cfg.SecurityTeam)/$($role.id)"; Write-Ok "$($cfg.SecurityTeam): security manager. Reads every repo, manages every alert, and can't push code"
$c = Set-Configuration $cfg '1-prevent.json'; Write-Ok "configuration $($c.name), $($c.enforcement)"
$s = Join-Configuration $cfg $c $cfg.Repos; Save-State $cfg 'prevent.json' @($s)
$s | ForEach-Object { Write-Host ("  {0,-24} {1,-24} {2}" -f $_.repo, $_.configuration, $_.status) }
Write-Host "`nNext: ./scan.ps1"
