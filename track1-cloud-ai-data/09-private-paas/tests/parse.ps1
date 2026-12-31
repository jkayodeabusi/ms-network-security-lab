$bad = 0
Get-ChildItem (Join-Path $PSScriptRoot '..\scripts') -Filter *.ps*1 | ForEach-Object {
    $e = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$null, [ref]$e)
    if ($e) { $script:bad++; Write-Host "FAIL $($_.Name): $($e[0].Message)" } else { Write-Host "PASS $($_.Name)" }
}
exit $bad
