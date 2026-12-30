<#
.SYNOPSIS
    T1·19 · Step 2 · Sends HR's leaver list to the Purview HR connector.

.DESCRIPTION
    Same sign-in and same upload address as Microsoft's sample script
    (github.com/microsoft/m365-compliance-connector-sample-scripts). Two differences: it checks the file first, and it makes
    a secret for this one upload and deletes it straight after, so no secret is left lying around.
    For a nightly job, keep the secret in a vault instead.
    Graph scope: Application.ReadWrite.All
.EXAMPLE
    .\upload-hr.ps1 -WhatIf      # shows who would be sent
#>
[CmdletBinding(SupportsShouldProcess)]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if (-not (Test-Path $script:Roster)) { throw 'No state/hr-roster.csv. Run plant-before.ps1 first.' }
$rows = @(Get-FeedRows)
if (-not $rows.Count) { throw 'Nobody to send: every leaver has InHrFeed = $false.' }
$bad = @(Test-HrRows $rows)
if ($bad.Count) { throw "HR file refused before upload: $($bad -join '; ')" }
Write-Step 2 "HR feed: $($rows.Count) of $(@(Import-Csv $script:Roster).Count) leavers"
if (-not $PSCmdlet.ShouldProcess("$($rows.Count) rows", 'upload to the HR connector')) { return }
if ("$($cfg.HrConnectorJobId)" -notmatch '^[0-9a-fA-F-]{36}$') { throw 'Set HrConnectorJobId in config.local.psd1. The portal shows it when you create the connector (guide, Step 2).' }

function Send-HrFile {
    param([string] $AppId, [string] $Secret, [string] $File)
    $token = (Invoke-RestMethod -Method Post -Uri "https://login.windows.net/$($cfg.TenantId)/oauth2/token?api-version=1.0" -ContentType 'application/x-www-form-urlencoded' -Body @{
        grant_type = 'client_credentials'; client_id = $AppId; client_secret = $Secret; tenant_id = $cfg.TenantId
        resource = 'https://microsoft.onmicrosoft.com/86dfdabb-5089-4a0c-880a-cfa5a790c5b1' }).access_token
    Add-Type -AssemblyName System.Net.Http
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $http = New-Object System.Net.Http.HttpClient; $form = New-Object System.Net.Http.MultipartFormDataContent
    $stream = [IO.File]::OpenRead($File)
    try {
        $http.DefaultRequestHeaders.Add('Authorization', "Bearer $token")
        $form.Add((New-Object System.Net.Http.StreamContent($stream)), 'file', [IO.Path]::GetFileName($File))
        $r = $http.PostAsync("https://webhook.ingestion.office.com/api/signals?jobid=$($cfg.HrConnectorJobId)", $form).GetAwaiter().GetResult()
        if (-not $r.IsSuccessStatusCode) { throw "Upload refused: HTTP $([int]$r.StatusCode) $($r.Content.ReadAsStringAsync().GetAwaiter().GetResult())" }
        return [int]$r.StatusCode
    } finally { $stream.Dispose(); $form.Dispose(); $http.Dispose() }
}

Connect-LabGraph -Config $cfg -Scopes 'Application.ReadWrite.All'
$app = Get-OneByName -Path 'applications' -Name $script:AppName
if (-not $app) { throw 'The HR connector app is missing. Run deploy.ps1 first.' }
# Plain text like Microsoft's example: no quotes, and no hidden UTF-8 marker that could spoil the first column's name.
$text = @('UserPrincipalName,ResignationDate,LastWorkingDate') + @($rows | ForEach-Object { "$($_.UserPrincipalName),$($_.ResignationDate),$($_.LastWorkingDate)" })
[IO.File]::WriteAllText($script:FeedFile, ($text -join "`r`n") + "`r`n", (New-Object Text.UTF8Encoding $false))

$key = Invoke-Graph -Method POST -Path "v1.0/applications/$($app.id)/addPassword" -What 'one-hour secret' -Body @{
    passwordCredential = @{ displayName = 'one upload'; endDateTime = [DateTime]::UtcNow.AddHours(1).ToString('o') } }
try {
    # A new secret takes a moment to work everywhere
    $code = Invoke-WithRetry -Match 'AADSTS7000215|AADSTS700016|invalid_client|unauthorized_client|\(401\)' -Do { Send-HrFile -AppId $app.appId -Secret $key.secretText -File $script:FeedFile }
} finally {
    Invoke-Graph -Method POST -Path "v1.0/applications/$($app.id)/removePassword" -What 'delete the secret' -Body @{ keyId = $key.keyId } | Out-Null
    $key = $null
}
@{ When = [DateTime]::UtcNow.ToString('o'); Http = $code; Rows = $rows } | ConvertTo-Json -Depth 5 | Set-Content -Path $script:Receipt -Encoding UTF8
Write-Host "  Accepted: HTTP $code, $($rows.Count) rows. The secret is gone."
Write-Portal 'check it landed: Settings > Data connectors > My connectors > the HR connector > Download log. RecordsSaved must match.'
