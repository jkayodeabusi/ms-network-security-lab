<#
.SYNOPSIS
    T2·07 Steps 5 to 7 · one real deploy, then the attacker's moves 2 to 5. You approve two runs in the browser.
.DESCRIPTION
    A refusal only counts if it is the RIGHT refusal: AADSTS700213 from Entra, or the branch rule from GitHub. A login that
    failed for any other reason stops the script. Move 1 needs no run: there is no secret to use. Needs: gh with repo, workflow.
.EXAMPLE
    ./run-moves.ps1
    ./run-moves.ps1 -Only NoEnvironment, Branch, OtherRepo     # the three that need no approval
#>
[CmdletBinding(SupportsShouldProcess)]
param([ValidateSet('Deploy', 'NoEnvironment', 'Branch', 'OtherRepo', 'Leak')] [string[]] $Only = @('Deploy', 'NoEnvironment', 'Branch', 'OtherRepo', 'Leak'),
      [switch] $IUnderstandThisIsNotATestOrg)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'azure.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
Assert-Gh -Scopes @('repo', 'workflow')
Assert-TestOrg -Config $cfg -IUnderstandThisIsNotATestOrg:$IUnderstandThisIsNotATestOrg
$repo = "$($cfg.Org)/$($cfg.AppRepo)"; $next = "$($cfg.Org)/$($cfg.PlaygroundRepo)"
$file = Join-Path $cfg.StateDir 'moves.json'
function Save-Move([string] $Name, $Value) {
    # Reads the file again first, so two runs started side by side don't overwrite each other
    $out = [ordered]@{}; if (Test-Path $file) { (Get-Content $file -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $out[$_.Name] = $_.Value } }
    $Value.ran = (Get-Date).ToString('o'); $out[$Name] = $Value; $out | ConvertTo-Json -Depth 5 | Set-Content -Path $file -Encoding UTF8
}

if ($Only -contains 'Deploy' -and $PSCmdlet.ShouldProcess("$repo deploy.yml", 'run (needs your approval)')) {
    Write-Step '5' 'The real deploy, from main'
    $r = Start-LabRun -Repo $repo -Workflow 'deploy.yml' -NeedsApproval
    if ($r.conclusion -ne 'success') { throw "deploy.yml ended with '$($r.conclusion)' $($r.aadsts -join ' '). If it says AADSTS700213, wait a few minutes and try again (facts E4)." }
    $r.marks | ForEach-Object { Write-Ok $_ }; Save-Move 'deploy' ([ordered]@{ conclusion = $r.conclusion; marks = $r.marks })
}
foreach ($m in @(@('NoEnvironment', $repo, 'attack-no-environment.yml', '6', 'Move 2: no environment'), @('OtherRepo', $next, 'attack-other-repo.yml', '6', 'Move 4: the repo next door'))) {
    if ($Only -notcontains $m[0] -or -not $PSCmdlet.ShouldProcess("$($m[1]) $($m[2])", 'run')) { continue }
    Write-Step $m[3] $m[4]
    $r = Start-LabRun -Repo $m[1] -Workflow $m[2]
    if (($r.marks -match 'REFUSED') -and $r.aadsts -notcontains 'AADSTS700213') { throw "The login failed, but not because of the subject: $($r.aadsts -join ' ') Look at the run." }
    $r.marks + $r.aadsts | ForEach-Object { Write-Ok $_ }; Save-Move $m[0] ([ordered]@{ conclusion = $r.conclusion; marks = $r.marks; aadsts = $r.aadsts })
}
if ($Only -contains 'Branch' -and $PSCmdlet.ShouldProcess("$repo deploy.yml from $($cfg.AttackBranch)", 'run')) {
    Write-Step '6' "Move 3: the real workflow, from branch $($cfg.AttackBranch)"
    $r = Start-LabRun -Repo $repo -Workflow 'deploy.yml' -Ref $cfg.AttackBranch
    $blocked = ($r.conclusion -eq 'failure' -and $r.steps -eq 0 -and ($r.annotations -join ' ') -match 'not allowed to deploy')
    Write-Ok "blocked by GitHub before any step ran: $blocked"
    $r.annotations | ForEach-Object { Write-Note $_ }; Save-Move 'Branch' ([ordered]@{ conclusion = $r.conclusion; blockedBeforeStart = $blocked; annotations = $r.annotations })
}
if ($Only -contains 'Leak' -and $PSCmdlet.ShouldProcess("$repo leak-demo.yml", 'run (needs your approval)')) {
    Write-Step '7' 'Move 5: a harmless marker, printed four ways'
    $canary = [IO.File]::ReadAllText((Join-Path $cfg.StateDir 'canary.txt')); $spaced = ($canary.ToCharArray() -join ' ')
    $r = Start-LabRun -Repo $repo -Workflow 'leak-demo.yml' -NeedsApproval
    $lines = @{}; foreach ($x in [regex]::Matches($r.log, '(?m)Z T207-(\d)-[A-Z0-9-]+ (.+?)\s*$')) { $lines[$x.Groups[1].Value] = $x.Groups[2].Value }
    $leak = [ordered]@{ raw = $lines['1'] -eq '***'; base64 = $lines['2'] -eq '***'; spacedReadable = $lines['3'] -eq $spaced; spacedRegistered = $lines['4'] -eq '***' }
    $leak.GetEnumerator() | ForEach-Object { Write-Ok "$($_.Key): $($_.Value)" }; Save-Move 'Leak' $leak
}
