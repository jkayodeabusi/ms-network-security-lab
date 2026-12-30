<#
.SYNOPSIS
    T1·07 · Reboots cloud gateway instance 0 (az network vnet-gateway reset) and shows what the plant line saw.

.DESCRIPTION
    A reset is the closest thing to planned maintenance you can trigger yourself. It is not identical.
    Writes state/maintenance-<resilient|single>-<time>.txt with the totals and one line per failed upload.
#>
[CmdletBinding(SupportsShouldProcess)]
param([int] $WatchMinutes = 4)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Invoke-Az account set --subscription $cfg.SubscriptionId | Out-Null
$rg = $cfg.ResourceGroup
if (-not $PSCmdlet.ShouldProcess('vgw-t107-cloud instance 0', 'reset')) { return }

$vip = Invoke-Az network public-ip show --resource-group $rg --name pip-vgw-t107-cloud-0 --query ipAddress --output tsv
$start = (Get-Date).ToUniversalTime().ToString('HH:mm:ss')
Write-Host "  $start UTC · resetting instance 0"
Invoke-Az network vnet-gateway reset --resource-group $rg --name vgw-t107-cloud --gateway-vip $vip | Out-Null
Start-Sleep -Seconds ($WatchMinutes * 60)

# Run Command returns only the last 4 KB, so count on the VM and send back the totals, failures and gaps.
$end = (Get-Date).ToUniversalTime().ToString('HH:mm:ss')
# A file, not an inline string: quotes don't survive PowerShell and az together.
$count = Join-Path $script:StateDir 'count.sh'
$awk = @'
awk -v s=START -v e=END_ '$1>=s && $1<=e {split($1,t,":"); x=t[1]*3600+t[2]*60+t[3]; n++; if (p && x-p>g) {g=x-p; at=$1}; p=x; if ($2=="FAIL") {f++; if (f<=60) print}} END {print "TOTAL", n+0, f+0, g+0, at}' /var/log/line-upload.log
'@
[IO.File]::WriteAllText($count, ($awk.Replace('START', $start).Replace('END_', $end) -replace "`r", ''))
$lines = @(Invoke-OnLine -Config $cfg -Command "@$count")
$total = -split (@($lines | Where-Object { $_ -like 'TOTAL *' })[0])
$summary = "$($total[1]) uploads, $($total[2]) failed, longest gap between tries $($total[3]) s (ending $($total[4]))"
$mode = if (@(Get-AzJson network vpn-connection list --resource-group $rg).name -contains 'cn-t107-plant-to-cloud1') { 'resilient' } else { 'single' }
$out = Join-Path $script:StateDir "maintenance-$mode-$($start -replace ':', '').txt"
@("reset at $start UTC, watched to $end · $mode · $summary") + @($lines | Where-Object { $_ -notlike 'TOTAL *' }) | Set-Content -Path $out -Encoding UTF8
Write-Host "  $summary. Log: $out"
