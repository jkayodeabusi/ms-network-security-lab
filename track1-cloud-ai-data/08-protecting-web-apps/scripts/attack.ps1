<#
.SYNOPSIS
    T1·08 · the bot swarm, in miniature. It only ever targets the addresses your own deploy.ps1 wrote to state/.
.DESCRIPTION
    Sends sign-in attempts and price requests with changing browser user agents and pauses, the way a
    scripted bot tries to look human. It comes from ONE IP address: it proves the rate limit and the
    origin lock-down, not protection against a botnet of thousands of addresses.
.EXAMPLE
    .\attack.ps1                 # through Front Door
    .\attack.ps1 -Direct         # around Front Door, straight to *.azurewebsites.net
    .\attack.ps1 -Api            # one caller against the API's per-key limit
#>
[CmdletBinding()]
param([switch] $Direct, [switch] $Api, [ValidateRange(20, 600)] [int] $Requests = 300)

. (Join-Path $PSScriptRoot 'common.ps1')
$null = Import-LabConfig
$o = Get-LabOutputs

if ($Api) {
    if (-not $o.apiUrl) { throw 'The API is not deployed (EnableApi).' }
    $token = New-LabToken -Subject 'scraper-1'
    $codes = foreach ($i in 1..40) { Get-HttpCode -Url "$($o.apiUrl)/catalogue/prices" -Header "Authorization: Bearer $token" }
    $label = "API, one token, 40 calls"
} else {
    $base = if ($Direct) { $o.shopDirectUrl } else { $o.shopUrl }
    $agents = @($script:BrowserUA,
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15',
        'Mozilla/5.0 (X11; Linux x86_64; rv:133.0) Gecko/20100101 Firefox/133.0')
    $perBatch = [math]::Ceiling($Requests / 10)
    $codes = foreach ($batch in 1..10) {
        $ua = $agents | Get-Random
        & curl.exe -s -Z --parallel-max 10 -X POST -d 'user=victim@example.com&password=guess' -A $ua -o NUL -w "%{http_code}\n" --max-time 30 "$base/login?try=[1-$perBatch]"
        Start-Sleep -Milliseconds (Get-Random -Minimum 100 -Maximum 800)
    }
    $label = if ($Direct) { 'sign-ins sent AROUND Front Door' } else { 'sign-ins sent through Front Door' }
}

$sum = [ordered]@{ '200' = 'answered'; '401' = 'reached the app (wrong password)'; '403' = 'blocked'; '429' = 'rate limited' }
Write-Host "`n$label · $([DateTime]::UtcNow.ToString('u'))"
$codes | Group-Object | Sort-Object Name | ForEach-Object {
    $what = $sum["$($_.Name)"]; if (-not $what) { $what = 'other' }
    Write-Host ("  HTTP {0}  x {1,-4} {2}" -f $_.Name, $_.Count, $what)
}
