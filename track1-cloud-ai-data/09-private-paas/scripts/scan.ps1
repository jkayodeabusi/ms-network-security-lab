# T1·09 · What a scanner on the internet sees: one anonymous request, no sign-in.
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$names = Get-LabNames -Config $cfg
$url = "https://$($names.BlobHost)/$script:SampleBlob"
$code = Get-PublicStatus -Url $url
if ($code -eq 200) { Write-Host "OPEN  HTTP $code  anyone can read the records" -ForegroundColor Red; $c = (Invoke-WebRequest -Uri $url -UseBasicParsing).Content; if ($c -is [byte[]]) { [Text.Encoding]::ASCII.GetString($c) } else { $c } }
elseif ($code) { Write-Host "CLOSED  HTTP $code" -ForegroundColor Green }
else { Write-Host 'No answer at all (check your own network).' }
