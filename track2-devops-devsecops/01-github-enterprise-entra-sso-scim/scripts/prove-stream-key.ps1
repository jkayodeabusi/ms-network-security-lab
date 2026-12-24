<#
.SYNOPSIS
    T2·01 Step 6 · proves what a leaked stream key can do: it can add an event. It can't read the hub's settings.
.DESCRIPTION
    Uses the github-send key in memory only and sends one test event over HTTPS. The key is never printed or saved.
    It doesn't show GitHub's own stream: that needs GitHub Enterprise Cloud. Needs: Azure CLI, access to the resource group.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [string] $ResourceGroup, [string] $Hub = 'github-audit', [string] $Rule = 'github-send')

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$cfg = Import-LabConfig -ScriptsDir $PSScriptRoot
$ns = "$(Invoke-Native { & az eventhubs namespace list -g $ResourceGroup --query '[0].name' -o tsv 2>$null } | Select-Object -Last 1)".Trim()
if (-not $ns) { throw "No Event Hubs namespace in $ResourceGroup. Deploy bicep/main.bicep first." }
$key = "$(Invoke-Native { & az eventhubs eventhub authorization-rule keys list -g $ResourceGroup --namespace-name $ns --eventhub-name $Hub --authorization-rule-name $Rule --query primaryKey -o tsv 2>$null } | Select-Object -Last 1)".Trim()
if ($key -notmatch '^[A-Za-z0-9+/]{42,}={0,2}$') { throw 'Azure did not return a key: look at the Azure CLI message, not at the hub.' }
$uri = "https://$ns.servicebus.windows.net/$Hub"
$exp = [DateTimeOffset]::UtcNow.AddMinutes(5).ToUnixTimeSeconds(); $enc = [uri]::EscapeDataString($uri)
$h = New-Object Security.Cryptography.HMACSHA256 (, [Text.Encoding]::UTF8.GetBytes($key))
$sig = [uri]::EscapeDataString([Convert]::ToBase64String($h.ComputeHash([Text.Encoding]::UTF8.GetBytes("$enc`n$exp"))))
$auth = "SharedAccessSignature sr=$enc&sig=$sig&se=$exp&skn=$Rule"; $key = $null

function Get-Status([string] $Method, [string] $Url, [string] $Body) {
    $a = @{ Method = $Method; Uri = $Url; Headers = @{ Authorization = $auth }; UseBasicParsing = $true }
    if ($Body) { $a.Body = $Body; $a.ContentType = 'application/json' }
    try { return @{ Code = [int](Invoke-WebRequest @a).StatusCode; Why = '' } }
    catch {
        if (-not $_.Exception.Response) { throw }
        $r = $_.Exception.Response; $why = "$($_.ErrorDetails.Message)"
        if (-not $why -and $r.GetResponseStream) { $why = (New-Object IO.StreamReader($r.GetResponseStream())).ReadToEnd() }
        return @{ Code = [int]$r.StatusCode; Why = $why }
    }
}
$T = New-ResultTable
$send = Get-Status POST "$uri/messages?api-version=2014-01" '{"action":"lab.test_event","note":"sent by prove-stream-key.ps1, not by GitHub"}'
Add-Result $T '6' 'the key can add an event' $(if ($send.Code -eq 201) { 'PASS' } else { 'FAIL' }) "HTTP $($send.Code)"
$read = Get-Status GET "${uri}?api-version=2014-01"
Add-Result $T '6' 'the key cannot read the hub settings' $(if ($send.Code -eq 201 -and $read.Code -in 401, 403 -and $read.Why -notmatch 'InvalidSignature') { 'PASS' } else { 'FAIL' }) "HTTP $($read.Code)"   # a bad signature is also 401, and proves nothing
exit (Show-Results $T (Join-Path $cfg.StateDir 'stream-key.txt'))
