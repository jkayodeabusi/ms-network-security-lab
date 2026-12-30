# T1·07 · Click-through guide

Screenshots of Steps 1 to 5 were taken on 2026-12-30 from the deployed lab, redacted. Step 6 has none: it has not
been run.

Sign in at `portal.azure.com` (Steps 1 to 5) and `entra.microsoft.com` (Step 6). Each step names the file that does
the same thing as code.

## Step 1 · Two networks  (`bicep/modules/network.bicep`)
1. Search **Virtual networks** > **Create**. Resource group `rg-t107-aldergate`, name `vnet-t107-cloud`, `10.70.0.0/16`.
2. Subnets: `GatewaySubnet` `10.70.255.0/24`, `snet-data` `10.70.1.0/24`.
3. Repeat for `vnet-t107-plant`, `10.17.0.0/16`: `GatewaySubnet` `10.17.255.0/24`, `snet-line` `10.17.1.0/24`.
4. Search **NAT gateways** > **Create**, one public IP, attach it to `snet-line`.
5. Search **Network security groups** > **Create** `nsg-t107-line`, add **Deny inbound from Internet**, attach to `snet-line`.

![The lab resource group](img/t1-07-step-01-resources.png)
*Taken during the one-tunnel test, so `cn-t107-plant-to-cloud1` and `lng-t107-cloud1` are missing from this list.*

![The two subnets of the plant network](img/t1-07-step-01-plant-subnets.png)

## Step 2 · Two gateways  (`bicep/modules/vpn-gateway.bicep`)
1. Search **Virtual network gateways** > **Create**: `vgw-t107-cloud`, **VPN**, SKU **VpnGw1AZ**, network `vnet-t107-cloud`.
2. **Enable active-active mode: Enabled** (two public IPs). **Configure BGP: Enabled**, ASN `65010`.
3. Create `vgw-t107-plant` the same way, active-active **Disabled**, BGP ASN `65020`. Each takes 30 to 45 minutes.

![Cloud gateway: VpnGw1AZ, active-active, BGP ASN 65010](img/t1-07-step-02-cloud-gateway.png)

## Step 3 · The tunnels  (`bicep/modules/tunnels.bicep`)
1. Note each gateway's public IPs and BGP peer IPs (gateway > **Configuration**).
2. Search **Local network gateways** > **Create** three: `lng-t107-plant` (the plant's IP and BGP, ASN 65020),
   `lng-t107-cloud0` and `lng-t107-cloud1` (the cloud's two IPs and BGP addresses, ASN 65010).
3. `vgw-t107-cloud` > **Connections** > **Add**: site-to-site, IKEv2, to `lng-t107-plant`. Make a long random shared key.
4. **BGP: Enabled**. **IPsec/IKE policy: Custom**: IKE `GCMAES256` / `SHA384` / `ECP384`, IPsec `GCMAES256` /
   `GCMAES256`, PFS `ECP384`, lifetime `27000` s.
5. On `vgw-t107-plant` add two connections, to `cloud0` and `cloud1`, with the same key and the same policy.
6. Proof: each connection says **Connected**; `vgw-t107-cloud` > **BGP peers** shows `10.17.0.0/16` learned.

![Cloud gateway connection: Connected](img/t1-07-step-03-cloud-connection.png)

![The plant has two connections, both Connected](img/t1-07-step-03-plant-connections.png)

![BGP on and the custom IPsec/IKE policy](img/t1-07-step-03-ipsec-policy.png)

![Plant gateway BGP peers: both cloud instances, routes learned](img/t1-07-step-03-bgp-peers.png)

## Step 4 · Private storage for the images  (`bicep/modules/storage.bicep`)
1. Search **Storage accounts** > **Create**, Standard LRS. **Public network access: Disabled**. **Storage account key
   access: Disabled**. Add container `inspection`.
2. **Networking** > **Private endpoints** > **Create**: target **blob**, in `snet-data`, with private DNS integration.
3. In zone `privatelink.blob.core.windows.net` > **Virtual network links**, also link `vnet-t107-plant`. This stands in
   for the plant's DNS server forwarding the zone.

![Public network access: Disabled](img/t1-07-step-04-public-access-off.png)

![Private DNS zone with two network links](img/t1-07-step-04-dns-zone.png)

## Step 5 · The inspection line  (`bicep/modules/line-vm.bicep`, `scripts/uploader.sh`)
1. Create `vm-t107-line` (Ubuntu 24.04, `Standard_F1als_v7`, `snet-line`, no public IP, system-assigned identity).
2. Storage account > **Access control (IAM)**: give that identity **Storage Blob Data Contributor**.
3. VM > **Operations** > **Run command** > **RunShellScript**: install `scripts/uploader.sh` as a service, then
   `tail /var/log/line-upload.log`. Proof: `OK 201 10.70.1.x`.

![The line VM, private address only](img/t1-07-step-05-line-vm.png)

![One role on one storage account for the VM identity](img/t1-07-step-05-blob-role.png)

## Step 6 · One app for the engineers, not the whole network  (`scripts/private-access.ps1`)
**Licence:** Entra Private Access (standalone or Entra Suite) plus Entra ID P1. Skip this step without it.
1. Entra admin center > **Global Secure Access** > **Get started** > **Activate**.
2. **Global Secure Access** > **Connect** > **Traffic forwarding** > turn on **Private access profile**.
3. In Azure, reset the password of `vm-t107-conn` (**Help** > **Reset password**) and connect to it (Azure Bastion;
   check the Developer option is offered in your region).
4. On that server: **Global Secure Access** > **Connect** > **Connectors** > **Download connector service**, install,
   sign in. **You** do this sign-in. Proof: the connector shows **Active**.
5. **Global Secure Access** > **Applications** > **Enterprise applications** > **New application**: name
   `T1-07 Plant line dashboard`, segment: the line VM's IP, port `8080`, TCP.
6. **Users and groups**: only `T1-07 Plant engineers`.
7. **Conditional Access**: require MFA for this app, **Report-only**.
8. On a test PC that is Entra joined, install the **Global Secure Access client** and open `http://<line VM IP>:8080`.
   Proof: the page opens; SSH to the same VM does not.

## Teardown
`scripts/teardown.ps1`, or delete `rg-t107-aldergate`. With Step 6, uninstall the connector and remove its app and group.
