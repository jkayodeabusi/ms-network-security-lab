<#
.SYNOPSIS
    T2·09 Step 2 · lets one exact version of a public package in: check it, ask you, save it in the feed, promote it to @Release.
.DESCRIPTION
    Saving copies the package into the feed, so it stays there even if npmjs removes it. A promotion can't be undone (facts F6).
    Needs: Node.js, npm, Azure CLI signed in as Feed Owner or Contributor.
.EXAMPLE
    ./approve-package.ps1 -Name semver -Version 7.8.6
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [ValidatePattern('^(@[a-z0-9-]+/)?[a-z0-9._-]+$')] [string] $Name, [Parameter(Mandatory)] [ValidatePattern('^\d+\.\d+\.\d+[\w.+-]*$')] [string] $Version)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
$null = Assert-AzLab -Config $cfg; Assert-AdoLab -Config $cfg

Invoke-Native { & node (Join-Path $PSScriptRoot 'judge-package.mjs') $Name $Version } | ForEach-Object { Write-Note "$_" }
if ($LASTEXITCODE -ne 0) { throw "$Name@$Version is not approved. Read the reasons above." }
if (-not $PSCmdlet.ShouldProcess("$Name@$Version", "copy into $($cfg.Feed) and approve for every build")) { return }
$reg = Get-FeedRegistry $cfg
$null = Invoke-Npm @('pack', "$Name@$Version", '--registry', $reg, '--pack-destination', $cfg.StateDir) -Registry $reg
Add-ToView -Config $cfg -Name $Name -Version $Version
# Who said yes, and when. Here it's a local file (git-ignored, it holds your account name). At work: approve in a pull request
[pscustomobject]@{ when = (Get-Date).ToString('o'); package = $Name; version = $Version; approvedBy = (Invoke-Az @('account', 'show')).user.name } |
    Export-Csv -Path (Join-Path $cfg.StateDir 'approvals.csv') -Append -NoTypeInformation -Encoding UTF8
Write-Ok "$Name@$Version is in the $($cfg.View) view"
