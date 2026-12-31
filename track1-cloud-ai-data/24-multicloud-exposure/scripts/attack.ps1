# T1-24 - does the key still open the data? Uses the same connection string the lab put on the
# web server (it does not break into the server). Lists the lab's made-up data and nothing else.
[CmdletBinding()] param([string] $Label = 'run')
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg
$cs = Get-StorageConnectionString $cfg
$r = Invoke-CliRaw az @('storage', 'blob', 'list', '--connection-string', $cs, '-c', 'subscribers', '-o', 'json', '--only-show-errors')
# Counted here: az.cmd on Windows mangles a --query with brackets in it.
if ($r.Ok) { $list = $r.Out | ConvertFrom-Json; "$Label  OPEN     the key lists $(@($list).Count) file(s) of subscriber data" }
elseif ($r.Err -match 'KeyBasedAuthenticationNotPermitted|Key based authentication is not permitted') { "$Label  BLOCKED  key sign-in is turned off on the account" }
else { "$Label  ERROR    $($r.Err)" }
