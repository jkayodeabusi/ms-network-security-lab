# T1·09 · The nslookup proof. Resolves the three names from your machine and from inside the company network.
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$names = Get-LabNames -Config $cfg
Write-Host 'From where you are sitting:'
foreach ($h in $names.BlobHost, $names.SqlHost, $names.VaultHost) {
    $ip = try { ([Net.Dns]::GetHostAddresses($h) | Select-Object -First 1).IPAddressToString } catch { 'no answer' }
    Write-Host "  $h  ->  $ip"
}
Write-Host 'From inside the company network:'
$r = Get-ProbeResult -Config $cfg -Names $names
foreach ($h in $r.Dns.Keys) { Write-Host "  $h  ->  $($r.Dns[$h])  $(if (Test-PrivateIp $r.Dns[$h]) { '(private)' } else { '(PUBLIC)' })" }
Write-Host "  blob read: HTTP $($r.Blob) · SQL port: $($r.SqlPort) · someone else's storage: HTTP $($r.Other)"
