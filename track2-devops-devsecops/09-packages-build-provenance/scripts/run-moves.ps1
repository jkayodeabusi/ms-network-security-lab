<#
.SYNOPSIS
    T2·09 Steps 4 to 8 · one good release, then three that must be refused.
.DESCRIPTION
    Needs: gh with repo, workflow. About 3 minutes, nearly all of it waiting.
    -OnlySuggestion repeats step 8 alone. Every full run adds a release and two signed statements to the public log.
#>
[CmdletBinding()]
param([switch] $OnlySuggestion, [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.AppRepo)"; $R = [ordered]@{ ran = (Get-Date).ToString('o') }
if ($OnlySuggestion) {
    $f = Join-Path $cfg.StateDir 'moves.json'; if (-not (Test-Path $f)) { throw 'Run ./run-moves.ps1 once without -OnlySuggestion first.' }
    $m = Get-Content $f -Raw | ConvertFrom-Json
    Write-Step '8' 'The package an assistant suggested'
    $m.suggestion = Start-LabRun -Repo $repo -Workflow 'ai-suggestion.yml'; Write-Note "$($m.suggestion.conclusion): $($m.suggestion.marks -join ', ')"
    $m | ConvertTo-Json -Depth 5 | Set-Content $f -Encoding UTF8; return
}
function Show($Run) { Write-Note "$($Run.conclusion): $($Run.marks -join ', ')" }

Write-Step '4' 'The trusted build: approved packages in, a signed and locked release out'
$R.release = Start-LabRun -Repo $repo -Workflow 'release.yml'; Show $R.release
$rel = Invoke-GhApi -Path "repos/$repo/releases/latest"; $R.version = $rel.tag_name; $R.immutable = [bool]$rel.immutable
Write-Note "release $($R.version), immutable: $($R.immutable)"
Write-Step '5' 'Deploy it: who built this?'
$R.deploy = Start-LabRun -Repo $repo -Workflow 'deploy.yml' -Inputs @{ version = $R.version; tamper = 'false' }; Show $R.deploy
Write-Step '6' 'The same file with one byte changed'
$R.tamper = Start-LabRun -Repo $repo -Workflow 'deploy.yml' -Inputs @{ version = $R.version; tamper = 'true' }; Show $R.tamper
Write-Step '7' 'A real signature from our own repo, but not from the trusted build'
$R.sideDoor = Start-LabRun -Repo $repo -Workflow 'side-door.yml'; Show $R.sideDoor
Write-Step '8' 'The package an assistant suggested'
$R.suggestion = Start-LabRun -Repo $repo -Workflow 'ai-suggestion.yml'; Show $R.suggestion
$R | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $cfg.StateDir 'moves.json') -Encoding UTF8

Write-Step '8b' 'For the inspector: every signed statement about this release, in one file'
$f = Join-Path $cfg.StateDir "evidence-$($R.version)"; $null = New-Item -ItemType Directory -Force $f
Invoke-Native { & gh release download $R.version -R $repo --dir $f --clobber } | Out-Null
$file = (Get-ChildItem $f -Filter 'pump-console-*.tgz')[0].FullName
$json = Invoke-Native { & gh attestation verify $file --repo $repo --signer-workflow "$($cfg.Org)/$($cfg.ToolsRepo)/.github/workflows/trusted-build.yml" --format json } | Out-String
if ($LASTEXITCODE -ne 0) { throw 'the evidence does not verify on this machine' }
[IO.File]::WriteAllText((Join-Path $f 'verification.json'), $json)
Write-Ok "checked again on this machine, no GitHub runner involved. Next: ./verify.ps1, then break-it.md."
