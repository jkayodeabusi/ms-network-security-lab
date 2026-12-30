# T1·07 · Connecting Factories to Azure with VPN, ExpressRoute and Entra Private Access

**Solution report** · status: **partly run live on 2026-12-30, then torn down.**

| | |
|---|---|
| **Company** | Aldergate Components, a parts maker (fictional) |
| **Who asks** | The plant manager, before a new inspection line goes live on Monday at 06:00 |
| **The problem** | one VPN tunnel carries the line's images, and an old client VPN opens the whole network to any engineer |
| **What must stay true** | one gateway instance can restart without losing uploads, and a password opens one thing |
| **Track and tags** | Track 1 · Networking · AZ-700 / SC-500 |

---

## 1. The business scenario

Cameras on the line photograph every part. The photos go to Azure, where a model is meant to learn what a bad part looks
like. Today there is one tunnel. Separately, 400 engineers use a client VPN that drops them on a flat network.

## 2. Every service and its job

| Service | Its job at Aldergate | What it stops | The one setting |
|---|---|---|---|
| **VPN gateway** (taught) | the encrypted way in from the plant | one instance being the only way in | active-active |
| **BGP** (taught) | share routes, drop a dead path | typed routes nobody updates | a session to each instance |
| **IPsec/IKE policy** (taught) | fix the encryption | two ends negotiating something weaker than you meant | identical on both ends |
| **Private endpoint and private DNS** (reused) | give storage a private address and name | a public door to the images | public network access Disabled |
| **Managed identity** (reused, T1·03) | sign the line in | a key on a factory computer | one role, one account |
| **ExpressRoute** (explained) | a private circuit for the main plant | images crossing the internet | private peering |
| **Route Server** (explained) | swap routes with a network appliance | hand-kept route tables | its own subnet |
| **Virtual WAN secured hub** (explained) | one hub for many sites, firewall inside | each site wired by hand | routing intent |
| **Point-to-site VPN** (explained) | a laptop joins the network | certificates to manage | Entra sign-in |
| **Entra Private Access** (built, not run) | publish one app to named people | a stolen password opening everything | app segment |
| **Entra Internet Access** (explained) | filter web traffic by who is asking | bad and unwanted sites | security profile linked to Conditional Access |

## 3. What the live run showed

| Test | Result |
|---|---|
| Verify, two tunnels | 18 PASS, 0 FAIL |
| Reboot a gateway instance, two tunnels | 0 of 27 uploads lost, longest gap between tries 11 s |
| One tunnel, typed routes: verify | 10 PASS, 5 FAIL |
| Same reboot, one tunnel | 1 of 61 uploads lost, longest gap 18 s |
| Restored | 18 PASS, 0 FAIL |

One run each. The gap was short. Don't read it as "one tunnel means a long outage".

**A trap:** after switching the running link to typed routes, both connections said Connected and carried nothing until
they were reset.

## 4. Cost

About $0.56 an hour while deployed: two VpnGw1AZ gateways, a NAT gateway, public IPs and one small VM (Sweden Central,
list prices 2026-12-30; the NAT and public IP rates are estimates). Private Access needs its own licence or Entra Suite.

## 5. Limits

- The plant is a second Azure network, so this is not a real factory link.
- A site-to-site VPN goes over the internet. It's encrypted, not private.
- On an ExpressRoute provider circuit, FastPath doesn't cover private endpoints. Traffic to the storage still passes
  through the ExpressRoute gateway.
- Route Server next to this VPN gateway would need the gateway's ASN changed to 65515 to swap routes with it.

See [adr-001](adr-001-two-tunnels-and-one-app.md) for the choices and [threat-notes](threat-notes.md) for what is left.
