<#
.SYNOPSIS
    T2·09 Step 9 · points the product's .npmrc at the public registry (Open), runs the AI suggestion again, then puts it back (Restore).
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
$repo = "$($cfg.Org)/$($cfg.AppRepo)"
if (-not (Get-LabRepo -Org $cfg.Org -Name $cfg.AppRepo -Topic $cfg.Topic)) { throw 'Run deploy.ps1 first.' }
$line = "registry=$(if ($Phase -eq 'Open') { 'https://registry.npmjs.org/' } else { Get-FeedRegistry $cfg $cfg.View })"

Write-Step '9' "Break it: $Phase"
if (-not $PSCmdlet.ShouldProcess("$repo/.npmrc", "set $($line -replace [regex]::Escape($cfg.AdoOrg), '<org>')")) { return }
$c = Invoke-GhApi -Path "repos/$repo/contents/.npmrc"
$new = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($c.content)) -replace '(?m)^registry=\S+', $line
$null = Invoke-GhApi -Method PUT -Path "repos/$repo/contents/.npmrc" -Body @{ message = "T2·09 break-it: $Phase"; sha = $c.sha; content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($new)) }
$want = if ($Phase -eq 'Open') { 'T209-PACKAGE-IN' } else { 'T209-PACKAGE-REFUSED' }
$x = Start-LabRun -Repo $repo -Workflow 'ai-suggestion.yml'; Write-Note ($x.marks -join ', '); $ok = $x.marks -contains $want
@{ ran = (Get-Date).ToString('o'); asExpected = $ok; marks = $x.marks } | ConvertTo-Json | Set-Content (Join-Path $cfg.StateDir "break-it-$Phase.json") -Encoding UTF8
if (-not $ok) { throw "Expected $want and didn't get it." }
Write-Ok $want
if ($Phase -eq 'Open') { Write-Host "`nNow restore it: ./break-it.ps1 -Phase Restore" -ForegroundColor Yellow }
