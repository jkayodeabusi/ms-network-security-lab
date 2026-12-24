<#
.SYNOPSIS
    T2·01 · proves leaver-audit's comparison on fixtures. No network, no sign-in. The member lists are what GitHub's docs
    say each identity model leaves behind (facts.md), not output from a live enterprise.
#>
. (Join-Path $PSScriptRoot '..\scripts\_leaver.ps1')
$roster = @(Import-Csv (Join-Path $PSScriptRoot 'fixtures\roster.csv'))
$cases = Get-Content (Join-Path $PSScriptRoot 'fixtures\cases.json') -Raw | ConvertFrom-Json
$fail = 0
foreach ($c in $cases) {
    $got = @(Compare-Roster -Roster $roster -Members $c.members -Credentials $c.credentials | ForEach-Object { "$($_.Login):$($_.Finding):$($_.Credentials)" })
    $ok = ($got -join '|') -ceq (@($c.expect) -join '|')
    if (-not $ok) { $fail++ }
    '{0}  {1}' -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $c.name
    '      found: {0}' -f $(if ($got) { $got -join ', ' } else { 'nobody' })
}
"failures: $fail of $(@($cases | ForEach-Object { $_ }).Count)"
exit $fail
