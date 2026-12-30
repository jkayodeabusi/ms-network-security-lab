<#
.SYNOPSIS
    T1·22 · Writes a made-up web traffic log (CSV) for the Cloud Discovery snapshot report. Runs offline.

.DESCRIPTION
    Fictional users, documentation IP addresses (RFC 5737), real public app domains. Dates are the last 7 days, because
    Cloud Discovery ignores events older than 90 days. The numbers are invented. They say nothing about the apps.
#>
[CmdletBinding()]
param([ValidateRange(50, 20000)] [int] $Rows = 1500, [int] $Seed = 122)

$apps = @(
    'chatgpt.com', 'claude.ai', 'gemini.google.com', 'www.perplexity.ai', 'chat.deepseek.com', 'huggingface.co', 'poe.com', 'www.midjourney.com', 'character.ai', 'chat.mistral.ai',   # generative AI
    'www.dropbox.com', 'wetransfer.com', 'www.box.com', 'mega.nz',                                       # file sharing
    'trello.com', 'www.notion.so', 'slack.com', 'www.canva.com', 'www.grammarly.com', 'www.docusign.com' # everyday work
)
$users = 1..18 | ForEach-Object { 'user{0:d2}@pennockvale.example' -f $_ }
$rnd = [System.Random]::new($Seed); $now = (Get-Date).ToUniversalTime()
$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add('Timestamp,SourceIP,User,DestinationIP,URL,TotalBytes,UploadBytes,Action')
for ($i = 0; $i -lt $Rows; $i++) {
    $n = if ($i -lt $apps.Count) { $i } else { $rnd.Next($apps.Count) }     # every app shows up at least once
    $u = $rnd.Next($users.Count); $up = $rnd.Next(500, 400000); $total = $up + $rnd.Next(2000, 900000)
    $when = $now.AddSeconds(-$rnd.Next(60, 7 * 86400)).ToString('yyyy-MM-dd HH:mm:ss', [cultureinfo]::InvariantCulture)
    $lines.Add(('{0},192.0.2.{1},{2},203.0.113.{3},https://{4}/,{5},{6},Allowed' -f $when, ($u + 10), $users[$u], ($n + 10), $apps[$n], $total, $up))
}
$dir = Join-Path (Split-Path -Parent $PSScriptRoot) 'state'
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
$file = Join-Path $dir 'sample-traffic.csv'
[System.IO.File]::WriteAllLines($file, $lines)      # UTF-8, no BOM
Write-Host "Wrote $Rows rows, $($apps.Count) apps: $file"
