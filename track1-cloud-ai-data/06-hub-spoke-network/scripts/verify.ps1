<#
.SYNOPSIS
    T1·06 · Reads the network back and prints PASS or FAIL for every step. Changes nothing.
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$rg = $cfg.ResourceGroup
$script:tally = @{ PASS = 0; FAIL = 0; SKIP = 0 }
function Check([int] $Step, [string] $What, [bool] $Ok) {
    $r = if ($Ok) { 'PASS' } else { 'FAIL' }
    $script:tally[$r]++
    Write-Host ("  {0}  Step {1}  {2}" -f $r, $Step, $What) -ForegroundColor $(if ($Ok) { 'Green' } else { 'Red' })
}
function Skip([int] $Step, [string] $What) { $script:tally.SKIP++; Write-Host "  SKIP  Step $Step  $What" -ForegroundColor Yellow }
function Get-Range([string] $Cidr) {
    $ip, $bits = $Cidr -split '/'
    $b = [System.Net.IPAddress]::Parse($ip).GetAddressBytes(); [array]::Reverse($b)
    $start = [uint64][BitConverter]::ToUInt32($b, 0)
    , @($start, ($start + [uint64][math]::Pow(2, 32 - [int]$bits) - 1))
}

$vnets = @(Invoke-Az network vnet list --resource-group $rg)
$ranges = @($vnets | ForEach-Object { $_.addressSpace.addressPrefixes }) + $cfg.OnPremRange
$overlap = $false
for ($i = 0; $i -lt $ranges.Count; $i++) {
    for ($j = $i + 1; $j -lt $ranges.Count; $j++) {
        $a = Get-Range $ranges[$i]; $b = Get-Range $ranges[$j]
        if ($a[0] -le $b[1] -and $b[0] -le $a[1]) { $overlap = $true }
    }
}
Check 1 'hub and two spokes, no range overlaps another or the data centre' ($vnets.Count -eq 3 -and -not $overlap)
$work = @($vnets | ForEach-Object { $_.subnets } | Where-Object { $_.name -eq 'snet-workload' })
Check 1 'spoke subnets are private (no default outbound access)' ($work.Count -eq 2 -and -not @($work | Where-Object { $_.defaultOutboundAccess -ne $false }))

foreach ($type in 'Connectivity', 'SecurityAdmin') {
    Check 2 "$type configuration is committed" ((Get-AvnmStatus $cfg $type).deploymentStatus -eq 'Deployed')
}
$peers = @(Invoke-Az network vnet peering list --resource-group $rg --vnet-name "vnet-$($cfg.Prefix)-hub")
Check 3 'the hub is peered to both spokes' (@($peers | Where-Object { $_.peeringState -eq 'Connected' }).Count -eq 2)
$back = @(foreach ($a in 'app01', 'app02') { Invoke-Az network vnet peering list --resource-group $rg --vnet-name "vnet-$($cfg.Prefix)-$a" })
Check 3 'spoke peerings accept traffic the hub firewall forwards' ($back.Count -eq 2 -and -not @($back | Where-Object { -not $_.allowForwardedTraffic }))
if (-not $cfg.UseHubGateway) { Skip 3 'gateway transit: there is no gateway in this run' }
else { Check 3 'spokes use the hub gateway' (-not @($back | Where-Object { -not $_.useRemoteGateways })) }

if (-not $cfg.EnableVms) { foreach ($s in 2, 4, 5, 6) { Skip $s 'needs the test VMs (EnableVms)' } }
else {
    $ip1 = Get-VmIp $cfg app01; $ip2 = Get-VmIp $cfg app02
    $vm1 = "vm-$($cfg.Prefix)-app01"
    foreach ($port in 22, 3389) {
        $f = Invoke-Az network watcher test-ip-flow --resource-group $rg --vm $vm1 --direction Inbound --protocol TCP --local "$($ip1):$port" --remote "$($ip2):50000"
        Check 2 "IP flow verify: port $port into app01 is $($f.access) by $($f.ruleName)" ($f.access -eq 'Deny')
    }
    $f = Invoke-Az network watcher test-ip-flow --resource-group $rg --vm $vm1 --direction Inbound --protocol TCP --local "$($ip1):22" --remote '10.60.0.197:50000'
    Check 2 "IP flow verify: Bastion's subnet can still reach port 22" ($f.access -eq 'Allow')
    foreach ($port in 22, 3389) {
        $r = Test-Port $cfg app02 $ip1 $port
        Check 2 "real connection app02 to app01 port $($port): $r" ($r -eq 'BLOCKED')
    }
    if (-not $cfg.EnableFirewall) { Skip 4 'no firewall in this run' }
    else {
        $hop = Invoke-Az network watcher show-next-hop --resource-group $rg --vm $vm1 --source-ip $ip1 --dest-ip 198.51.100.10
        Check 4 "next hop to the internet is the firewall ($($hop.nextHopType) $($hop.nextHopIpAddress))" ($hop.nextHopType -eq 'VirtualAppliance' -and $hop.nextHopIpAddress -eq '10.60.0.4')
    }
    if (-not ($cfg.EnableNat -and $cfg.EnableFirewall)) { Skip 5 'no NAT Gateway in this run' }
    else {
        $nat = (Invoke-Az network public-ip show --resource-group $rg --name "pip-$($cfg.Prefix)-nat").ipAddress
        $seen = Invoke-VmShell $cfg app01 'curl -s --max-time 20 https://api.ipify.org'
        Check 5 'the internet sees the NAT Gateway address' ($seen -eq $nat)
    }
    $name = Invoke-VmShell $cfg app02 'getent hosts orders.brackmoor.internal | cut -d" " -f1'
    Check 6 'app02 resolves orders.brackmoor.internal to app01' ($name -eq $ip1)
}
if (-not $cfg.EnableResolver) { Skip 6 'no DNS Private Resolver in this run' }
else {
    $in = Invoke-Az rest --method get --url "https://management.azure.com/subscriptions/$($cfg.SubscriptionId)/resourceGroups/$rg/providers/Microsoft.Network/dnsResolvers/dnspr-$($cfg.Prefix)/inboundEndpoints?api-version=2022-07-01"
    Check 6 'the resolver has an inbound endpoint on-premises DNS can forward to' ([bool]$in.value[0].properties.ipConfigurations[0].privateIpAddress)
}
if (-not $cfg.EnableFlowLogs) { Skip 7 'no flow log in this run' }
else {
    $fl = Invoke-Az network watcher flow-log show --location $cfg.Location --name "fl-$($cfg.Prefix)-app01"
    Check 7 'VNet flow log is on for app01' ([bool]$fl.enabled)
}
Write-Host ("`n{0} PASS, {1} FAIL, {2} SKIP" -f $script:tally.PASS, $script:tally.FAIL, $script:tally.SKIP)
