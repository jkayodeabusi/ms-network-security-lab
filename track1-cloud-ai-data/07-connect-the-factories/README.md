# T1·07 · Connecting Factories to Azure with VPN, ExpressRoute and Entra Private Access

**Active-active VPN with BGP and a custom IPsec policy, private storage for inspection images, and one published app
for engineers in place of a network-wide VPN.** Track 1 · Networking.

- [Click-through guide](guide/click-through.md)
- [Break it](break-it.md)
- [Architecture](architecture/solution-report.md), with an [interactive version](architecture/solution-report.html) and the [diagram](architecture/diagram.md)

**Status: partly run live on 2026-12-30** in a test subscription. Real output is in `evidence/live/`. The [guide](guide/click-through.md) has the screenshots. Step 6 (Private Access) has not been run.

| Test | Result |
|---|---|
| Verify, both tunnels | 18 PASS, 0 FAIL |
| Reboot a gateway instance, two tunnels | 0 uploads lost |
| Break it: one tunnel, no BGP | verify 10 PASS, 5 FAIL |
| Reboot, one tunnel | 1 upload lost, 18 s gap |

> **COST / LICENCE**
> - About **$0.56 an hour** while deployed (two VpnGw1AZ gateways, NAT gateway, public IPs, one small VM; Sweden
>   Central list prices, 2026-12-30). **Run `teardown.ps1` the same day.**
> - **Step 6** needs Microsoft Entra Private Access (standalone or Entra Suite) and Entra ID P1, plus a second VM. Off
>   by default.
> - **ExpressRoute is not built.** It needs a circuit from a connectivity provider.

## The problem

Aldergate Components (fictional) has three plants. Cameras inspect parts, and the images train a model in Azure. There
is one VPN tunnel. When the gateway had maintenance, the line stopped uploading. And 400 engineers use an old client
VPN, so one stolen password opens the whole flat network.

## What each part does

| Part | Job | Hands to | Setting that matters |
|---|---|---|---|
| VPN gateway (active-active) | Encrypted way in from the plant | BGP | two instances, two public IPs |
| BGP | Learns routes, drops a dead tunnel | the cloud network | a tunnel to **each** instance |
| IPsec/IKE policy | Fixes the encryption both ends use | the tunnel | identical on both ends |
| Private endpoint + private DNS | Storage with no public door | the upload | public network access Disabled |
| Managed identity | The line signs in with no secret | storage | one role, one account |
| Entra Private Access | One app for named engineers | Conditional Access | app segment: one IP, one port |

## Run it

```powershell
.\scripts\deploy.ps1 -WhatIf
.\scripts\deploy.ps1
.\scripts\verify.ps1
.\scripts\simulate-maintenance.ps1
.\scripts\teardown.ps1
```

## What this lab does and doesn't prove

- The "plant" is a second Azure network with its own VPN gateway. Its traffic to Azure does **not** cross the public
  internet the way a real factory's would.
- With a real site-to-site VPN, images travel **over the internet, encrypted**. To keep them off the internet you need
  ExpressRoute private peering (design only here), and add IPsec or MACsec if the link itself must be encrypted.
- **Explained in the video, not built:** ExpressRoute (FastPath, BFD, Global Reach), Azure Route Server, Virtual WAN
  with a secured hub, point-to-site VPN, Entra Internet Access.
