<#
.SYNOPSIS
    T2·06 · Step 1 · read-only audit: every `uses:` in every workflow of the org, and how it is pinned.
.DESCRIPTION
    SHA = a full 40-character commit (immutable). TAG = a version tag (movable, facts H4). BRANCH = anything else.
    LOCAL = ./path. DOCKER = docker://. Also flags workflows with permissions: write-all and the triggers that need
    care (pull_request_target, workflow_run, issues, issue_comment). Run it before turning on SHA pinning (Step 2).
    Needs: gh with scope repo. Changes nothing.
#>
[CmdletBinding()]
param([string] $Org)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
if (-not $Org) { $Org = $cfg.Org }
Assert-Gh -Scopes @('repo')

Write-Step '1' "Pin audit for $Org (read-only)"
$repos = @(Invoke-GhApi -Path "orgs/$Org/repos?per_page=100&type=all" -Paginate | Where-Object { -not $_.archived })
$rows = New-Object System.Collections.Generic.List[object]
foreach ($repo in $repos) {
    $files = Invoke-GhApi -Path "repos/$Org/$($repo.name)/contents/.github/workflows" -AllowNotFound
    $hasLock = [bool]@($files | Where-Object name -eq 'actions.lock').Count
    foreach ($f in @($files | Where-Object { $_.name -match '\.ya?ml$' })) {
        $blob = Invoke-GhApi -Path "repos/$Org/$($repo.name)/contents/$($f.path)"
        $text = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($blob.content -replace '\s', '')))
        $triggers = @('pull_request_target', 'workflow_run', 'issue_comment', 'issues') | Where-Object { $text -match "(?m)^\s*-?\s*$_\s*:?" }
        foreach ($m in [regex]::Matches($text, '(?m)^\s*(?:-\s*)?uses:\s*([^\s#]+)')) {
            $u = $m.Groups[1].Value.Trim("'`"")
            $ref = if ($u -match '@') { ($u -split '@')[-1] } else { '' }
            $kind = if ($u -like './*') { 'LOCAL' } elseif ($u -like 'docker://*') { 'DOCKER' }
                    elseif ($ref -match '^[0-9a-f]{40}$') { 'SHA' } elseif ($ref -match '^v?\d') { 'TAG' } else { 'BRANCH' }
            $rows.Add([pscustomobject]@{
                Repo = $repo.name; File = $f.name; Uses = $u; Pin = $kind; Locked = $hasLock
                WriteAll = [bool]($text -match '(?m)^permissions:\s*write-all'); Triggers = $triggers -join ','
            })
        }
    }
}
$rows | Sort-Object Pin, Repo | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$csv = Join-Path $cfg.StateDir 'audit-pins.csv'
$rows | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8
$movable = @($rows | Where-Object { $_.Pin -in 'TAG', 'BRANCH' -and -not $_.Locked }).Count
Write-Host ("uses: lines {0} · movable refs (tag/branch) not covered by a lockfile: {1} · saved {2}" -f $rows.Count, $movable, $csv)
