<#
.SYNOPSIS
    T1·07 · Reads Azure back and prints PASS / FAIL / WARN per step. Exits 1 if anything FAILs.

.DESCRIPTION
    The rules are fixed. It does NOT read Resilient from config.psd1, so the break-it can't hide from it.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Invoke-Az account set --subscription $cfg.SubscriptionId | Out-Null
$rg = $cfg.ResourceGroup
$results = [System.Collections.Generic.List[object]]::new()
function Test-Rule { param([int] $Step, [string] $Check, $Ok, [string] $Detail = '')
    $results.Add([pscustomobject]@{ Step = $Step; Status = $(if ($Ok) { 'PASS' } else { 'FAIL' }); Check = $Check; Detail = $Detail }) }

# Step 2 · The cloud gateway
$gw = Get-AzJson network vnet-gateway show --resource-group $rg --name vgw-t107-cloud
Test-Rule 2 'Cloud gateway is active-active' $gw.activeActive
Test-Rule 2 'Cloud gateway is route-based with BGP' ($gw.vpnType -eq 'RouteBased' -and $gw.enableBgp)
Test-Rule 2 'Cloud gateway SKU is zone-redundant' ($gw.sku.name -like '*AZ') $gw.sku.name

# Step 3 · The tunnels
$conns = @(Get-AzJson network vpn-connection list --resource-group $rg)
$plantSide = @($conns | Where-Object { $_.name -like 'cn-t107-plant-to-cloud*' })
Test-Rule 3 'The plant has a tunnel to each of the two cloud instances' ($plantSide.Count -eq 2) "$($plantSide.Count) connection(s)"
foreach ($c in $conns) {
    $one = Get-AzJson network vpn-connection show --resource-group $rg --name $c.name
    Test-Rule 3 "$($c.name): connected" ($one.connectionStatus -eq 'Connected') $one.connectionStatus
    Test-Rule 3 "$($c.name): BGP on" $one.enableBgp
    $p = @($one.ipsecPolicies)
    Test-Rule 3 "$($c.name): custom IPsec/IKE policy" ($p.Count -eq 1 -and $p[0].ikeEncryption -eq 'GCMAES256' -and $p[0].pfsGroup -eq 'ECP384')
}
$peers = @((Get-AzJson network vnet-gateway list-bgp-peer-status --resource-group $rg --name vgw-t107-cloud).value | Where-Object { $_.state -eq 'Connected' -and $_.asn -eq 65020 })
Test-Rule 3 'The cloud gateway hears the plant over BGP from both instances' (@($peers.localAddress | Sort-Object -Unique).Count -eq 2) "$($peers.Count) session(s)"
$routes = @((Get-AzJson network vnet-gateway list-learned-routes --resource-group $rg --name vgw-t107-cloud).value | Where-Object { $_.network -eq '10.17.0.0/16' -and $_.origin -eq 'EBgp' })
Test-Rule 3 'The plant network is a learned route, not a typed one' ($routes.Count -ge 1)

# Step 4 · Storage
$st = @(Get-AzJson storage account list --resource-group $rg)[0]
Test-Rule 4 'Storage has no public network access' ($st.publicNetworkAccess -eq 'Disabled')
Test-Rule 4 'Storage account keys are off' ($st.allowSharedKeyAccess -eq $false)

# Step 5 · The line
$lines = @(Invoke-OnLine -Config $cfg -Command 'tail -n 6 /var/log/line-upload.log')
$ok = @($lines | Where-Object { $_ -match ' OK 201 10\.70\.' })
Test-Rule 5 'The last 6 uploads worked, to a private 10.70 address' ($ok.Count -eq 6) "$($ok.Count) of $($lines.Count)"

$results | Sort-Object Step | Format-Table Step, Status, Check, Detail -AutoSize -Wrap | Out-String -Width 160 | Write-Host
$fail = @($results | Where-Object Status -eq 'FAIL').Count
Write-Host "$($results.Count - $fail) PASS, $fail FAIL"
if ($fail) { exit 1 }
