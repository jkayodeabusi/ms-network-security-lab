<#
.SYNOPSIS
    T2·15 Step 6 · a pull request that would open a storage account to everybody. The scanner answers on the line itself.
.DESCRIPTION
    Opens the pull request, waits for infra-scan, prints what it says, and closes the pull request again. Nothing is deployed: the
    template is only read.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $IUnderstandThisIsNotATestOrg)
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot -Latch:$IUnderstandThisIsNotATestOrg; $repo = "$($cfg.Org)/$($cfg.Exposed)"
if (-not $PSCmdlet.ShouldProcess($repo, 'open a pull request, read the scan, close it')) { return }
Write-Step '6' 'Infrastructure is code too'
$branch = "public-posters-$((Get-Date).ToString('MMddHHmm'))"; $since = (Get-Date).AddSeconds(-5)
$sha = Push-Files $cfg $cfg.Exposed $branch @('fixes\public-posters') 'Quick fix: let everybody read the posters'
$pull = New-Pull $cfg $cfg.Exposed $branch 'Quick fix: let everybody read the posters' 'The posters did not load. This helps.'
$run = Wait-Run -Repo $repo -Workflow 'infra-scan.yml' -Since $since -TimeoutSeconds 900
if ($run.conclusion -ne 'success') { throw "infra-scan ended with '$($run.conclusion)'. Look at the run on GitHub." }
$on = @(Wait-For -Minutes 5 -What 'the results of the scan' -Test { $a = @(Invoke-GhApi -Path "repos/$repo/code-scanning/alerts?ref=refs/pull/$($pull.number)/merge&state=open&per_page=100" | ForEach-Object { $_ } | Where-Object { $_.tool.name -ne 'CodeQL' }); if ($a) { , $a } })
$old = @(Invoke-GhApi -Path "repos/$repo/code-scanning/alerts?ref=refs/heads/main&state=open&per_page=100" | ForEach-Object { $_ } | Where-Object { $_.tool.name -ne 'CodeQL' } | ForEach-Object number)
$new = @($on | Where-Object { $old -notcontains $_.number })
foreach ($a in $new) { Write-Host ("  NEW  {0,-18} {1} (line {2}): {3}" -f $a.tool.name, $a.most_recent_instance.location.path, $a.most_recent_instance.location.start_line, $a.rule.description) }
Save-State $cfg 'infra.json' ([ordered]@{ pull = $pull.number; new = @($new | ForEach-Object { [ordered]@{ tool = $_.tool.name; rule = $_.rule.id; says = $_.rule.description; line = $_.most_recent_instance.location.start_line } }) })
$null = Invoke-GhApi -Method PATCH -Path "repos/$repo/pulls/$($pull.number)" -Body @{ state = 'closed' }
Write-Ok "pull request $($pull.number): $($new.Count) new findings. Closed, not merged"
