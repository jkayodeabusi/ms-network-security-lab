<# No Azure needed: script syntax and the gate's truth table. #>
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"
$fail = 0
foreach ($f in Get-ChildItem $PSScriptRoot -Filter *.ps1) {
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errors)
    if ($errors) { $fail++; "FAIL parse $($f.Name): $($errors[0].Message)" } else { "PASS parse $($f.Name)" }
}
$cases = @(
    @('No threats found', $true,  $true),  @('Malicious', $true,  $false),
    @('',                 $true,  $false), @('Error',     $true,  $false),
    @('Not scanned',      $true,  $false),
    @('No threats found', $false, $true),  @('Malicious', $false, $false),
    @('',                 $false, $true),  @('Error',     $false, $true)
)
foreach ($c in $cases) {
    $got = Test-PromoteAllowed $c[0] $c[1]
    $label = "gate strict=$($c[1]) result='$($c[0])' -> $got"
    if ($got -eq $c[2]) { "PASS $label" } else { $fail++; "FAIL $label" }
}
"$fail FAIL"
if ($fail) { exit 1 }
