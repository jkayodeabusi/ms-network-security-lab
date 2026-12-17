<#
.SYNOPSIS
    T2·05 · Step 1 · Drift report: every workflow file in an org, read through the REST API, in one table.
.DESCRIPTION
    Read-only. For each repo and each file in .github/workflows it reports:
      - runner labels (runs-on), flagged RETIRED / DEPRECATED / FLOATING from config.psd1
      - actions used and how they're referenced (tag, branch, SHA)
      - whether the file CALLS a reusable workflow (good) or is a pasted pipeline (drift)
      - workflow-level write-all permissions
    Works on any org you can read, including your real one (it changes nothing). Writes state/drift-report.csv.
.EXAMPLE
    ./drift-report.ps1                 # the org from config
    ./drift-report.ps1 -Org my-real-org
#>
[CmdletBinding()]
param([string] $Org, [string] $ReusableWorkflowPath = 'platform-workflows/.github/workflows/build-service.yml')

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
if (-not $Org) { $Org = $cfg.Org }
Assert-Gh -Scopes @('repo')

Write-Step '1' "Drift report for $Org (read-only)"
$repos = @(Invoke-GhApi -Path "orgs/$Org/repos?per_page=100&type=all" -Paginate | Where-Object { -not $_.archived })
Write-Note "$($repos.Count) repos"

$rows = New-Object System.Collections.Generic.List[object]
foreach ($repo in $repos) {
    $files = Invoke-GhApi -Path "repos/$Org/$($repo.name)/contents/.github/workflows" -AllowNotFound
    foreach ($f in @($files | Where-Object { $_.name -match '\.ya?ml$' })) {
        $blob = Invoke-GhApi -Path "repos/$Org/$($repo.name)/contents/$($f.path)"
        $text = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($blob.content -replace '\s', '')))

        $labels = @([regex]::Matches($text, '(?m)^\s*runs-on:\s*\[?\s*([^\]\r\n#]+)') | ForEach-Object { $_.Groups[1].Value.Trim(" '`"") })
        $flags = @()
        foreach ($l in $labels) {
            if ($cfg.RetiredLabels -contains $l)    { $flags += "RETIRED:$l" }
            elseif ($cfg.DeprecatedLabels -contains $l) { $flags += "DEPRECATED:$l" }
            elseif ($cfg.FloatingLabels -contains $l)   { $flags += "FLOATING:$l" }
        }
        $uses = @([regex]::Matches($text, '(?m)^\s*(?:-\s*)?uses:\s*([^\s#]+)') | ForEach-Object { $_.Groups[1].Value.Trim("'`"") })
        $refKinds = @($uses | Where-Object { $_ -match '@' -and $_ -notmatch '^\./' } | ForEach-Object {
            $ref = ($_ -split '@')[-1]
            if ($ref -match '^[0-9a-f]{40}$') { 'sha' } elseif ($ref -match '^v?\d') { 'tag' } else { "BRANCH:$ref" }
        } | Sort-Object -Unique)
        $calls = [bool]($uses | Where-Object { $_ -like "*$ReusableWorkflowPath@*" })

        $rows.Add([pscustomobject]@{
            Repo        = $repo.name
            File        = $f.name
            Kind        = if ($calls) { 'CALLER' } elseif ($text -match '(?m)^\s*workflow_call:') { 'REUSABLE' } elseif ($f.name -like '*-test.y*ml') { 'TEST' } else { 'COPY' }
            RunsOn      = ($labels | Sort-Object -Unique) -join ', '
            Flags       = $flags -join ', '
            RefKinds    = $refKinds -join ', '
            WriteAll    = [bool]($text -match '(?m)^permissions:\s*write-all')
        })
    }
}

$rows | Sort-Object Kind, Repo | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$csv = Join-Path $cfg.StateDir 'drift-report.csv'
$rows | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8
$copies = @($rows | Where-Object Kind -eq 'COPY').Count
$flagged = @($rows | Where-Object { $_.Flags }).Count
Write-Host ("Copies (not calling the reusable workflow): {0} · files with retired/deprecated/floating labels: {1} · saved {2}" -f $copies, $flagged, $csv)
