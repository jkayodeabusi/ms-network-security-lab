# T1·06 click-through: the same network in the portal

**Screenshots are pending, and these steps have not been walked through on a working deployment yet.** Do either this or `scripts/deploy.ps1`, not both. `scripts/verify.ps1` checks both. Region: East US 2. Resource group: `rg-t106-brackmoor`.

Azure Firewall, NAT Gateway and the resolver bill by the hour. Delete the resource group the same day.

## Step 1 · The IP plan (`bicep/modules/hub.bicep`, `spoke.bicep`)
1. Search **Virtual networks** → **+ Create**. Name `vnet-t106-hub`, address space `10.60.0.0/22`.
2. **IP addresses** tab, add: `AzureFirewallSubnet` 10.60.0.0/26, `AzureFirewallManagementSubnet` 10.60.0.64/26, `GatewaySubnet` 10.60.0.128/27, `AzureBastionSubnet` 10.60.0.192/26, `snet-private-endpoints` 10.60.1.0/27, `snet-dns-inbound` 10.60.1.32/28 (delegate to `Microsoft.Network/dnsResolvers`).
3. Create `vnet-t106-app01` (10.60.4.0/24) and `vnet-t106-app02` (10.60.5.0/24), each with `snet-workload` (/26) and **Enable private subnet** ticked.
4. Search **Network security groups** → create one per spoke, allow TCP 22 and 3389 from **Any** (the team's mistake), and attach it to `snet-workload`.

## Step 2 · Virtual Network Manager (`bicep/modules/avnm.bicep`)
1. Search **Network managers** → **+ Create**. Name `vnm-t106`, features **Connectivity** and **Security admin**, scope: your test subscription.
2. In `vnm-t106`: **Network groups** → **+ Create** `ng-spokes` → add both spoke VNets. (At 30 teams, use **Create Azure Policy** here for dynamic membership.)
3. **Configurations** → **+ Create** → **Connectivity configuration** `cc-hub-spoke`: topology **Hub and spoke**, hub `vnet-t106-hub`, spoke group `ng-spokes`, **untick** "Use hub as a gateway" (there is no gateway).
4. **Configurations** → **+ Create** → **Security admin configuration** `sac-org` → rule collection on `ng-spokes`:
   - `allow-bastion`: priority 90, **Allow**, inbound TCP, source 10.60.0.192/26, ports 22,3389.
   - `deny-ssh-rdp`: priority 100, **Deny**, inbound TCP, source `*`, ports 22,3389.
5. **Deployments** → **Deploy configurations**: deploy both to East US 2. Until you do this, nothing changes.

## Step 3 · Peering and gateway transit
1. Open `vnet-t106-hub` → **Settings** → **Peerings**: two peerings, **Connected**.
2. Open `vnet-t106-app01` → **Peerings** → the peering: forwarded traffic is allowed.
3. With a gateway in the hub you would tick "Use hub as a gateway" in step 2. Without one, that peering fails.

## Step 4 · Azure Firewall and the route (`bicep/modules/firewall.bicep`, `spoke.bicep`)
1. Search **Firewalls** → **+ Create**: `afw-t106`, SKU **Basic**, new policy `afwp-t106`, VNet `vnet-t106-hub`, a public IP and a management public IP.
2. Open `afwp-t106` → **Network rules** → allow TCP 22,3389 from 10.60.4.0/23 to 10.60.4.0/23. **Application rules** → allow HTTPS to `api.ipify.org` from 10.60.4.0/23.
3. Search **Route tables** → one per spoke: route `0.0.0.0/0` → **Virtual appliance** → the firewall's private IP (10.60.0.4); **Propagate gateway routes: No**; attach to `snet-workload`.

## Step 5 · NAT Gateway (`bicep/modules/hub.bicep`)
Search **NAT gateways** → **+ Create**: `ng-t106`, **Standard**, a new public IP, subnet **`AzureFirewallSubnet`** of the hub. Not a spoke: the spoke's route would bypass it.

## Step 6 · Names (`bicep/modules/dns.bicep`)
1. Search **Private DNS zones** → `brackmoor.internal` → **Virtual network links**: all three VNets. **Recordsets** → A record `orders` = app01's private IP.
2. Search **DNS private resolvers** → `dnspr-t106` in the hub → **Inbound endpoints** → subnet `snet-dns-inbound`. On-premises DNS would forward `brackmoor.internal` to this address.

## Step 7 · Prove it with Network Watcher (`scripts/verify.ps1`)
1. Search **Network Watcher** → **IP flow verify**: VM `vm-t106-app01`, inbound TCP, local port 3389, remote 10.60.5.4. Expect **Access denied** by `deny-ssh-rdp`.
2. **Next hop**: from app01 to 198.51.100.10. Expect **VirtualAppliance** 10.60.0.4.
3. Open app01's network interface → **Help** → **Effective routes**.
4. **Network Watcher** → **Flow logs** → **+ Create**: VNet `vnet-t106-app01`, a storage account.

## The AI beat · Ask Azure Copilot, then check it (portal only)
1. Open **Copilot** in the portal's top bar and ask: *"Why does traffic from vm-t106-app01 to the internet go through 10.60.0.4?"*
2. Check the answer against step 7's effective routes and next hop. Copilot explains; Network Watcher proves.
