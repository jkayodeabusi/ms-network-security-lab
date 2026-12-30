<#
.SYNOPSIS
    T1·21 · The incident, replayed as an ordinary employee: can the pilot user open the salary file, and does search find it?
    Copilot shows a person only what that person can already open, so this works without a Copilot licence. It is NOT Copilot itself.
    Graph scopes: Files.Read.All, Sites.Read.All. SIGN IN AS THE PILOT USER, in a private browser window, with the code it shows. An admin must have consented to the scopes.
#>
param()
. "$PSScriptRoot\common.ps1"
$cfg = Import-LabConfig
$siteId = (Get-LabState).SiteId
if (-not $siteId) { throw 'Run plant-graph.ps1 first.' }
Connect-LabGraph $cfg -Scopes 'Files.Read.All', 'Sites.Read.All' -ExpectUser $cfg.PilotUser -DeviceCode   # a code, so Windows can't pick your admin account for you
$g = 'https://graph.microsoft.com/v1.0'
try { $null = Invoke-MgGraphRequest -Method GET -Uri "$g/sites/$siteId/drive/root:/$($cfg.FileName)"; $opens = $true }
catch { if ("$_" -match '403|404|Forbidden|NotFound|accessDenied|itemNotFound') { $opens = $false } else { throw } }   # a network error is not a "no"
$body = @{ requests = @(@{ entityTypes = @('driveItem'); query = @{ queryString = $cfg.Marker }; size = 25 }) } | ConvertTo-Json -Depth 6
$r = Invoke-MgGraphRequest -Method POST -Uri "$g/search/query" -Body $body -ContentType 'application/json'
$hits = @($r.value | ForEach-Object { $_.hitsContainers } | ForEach-Object { $_.hits } | Where-Object { $_ -and $_.resource.name -eq $cfg.FileName }).Count
"opens the salary file directly : $(if ($opens) { 'YES' } else { 'no' })"
"search finds it               : $(if ($hits) { 'YES' } else { 'no' })"
if ($opens -and -not $hits) { 'Search is behind: a new file takes time to be indexed. The permission is what counts.' }
if ($opens -or $hits) { "`nEXPOSED: Copilot could use this file to answer this person."; exit 1 }
"`nNot exposed to this person."; exit 0
