# T1·07 · Connecting Factories to Azure with VPN, ExpressRoute and Entra Private Access: architecture

**Interactive version:** `architecture/solution-report.html` in this folder. It uses the official Azure icons, and lets you
pick a path or a phase, or play the story.

> Status: VPN and storage run live on 2026-12-30, then torn down. Private Access was not run. Dotted boxes are design only.

```mermaid
flowchart LR
  subgraph PLANT["Plant · stand-in network 10.17.0.0/16"]
    line["Inspection line VM<br/>managed identity"]
    dev["Plant VPN gateway<br/>one instance"]
  end
  subgraph AZ["Azure · 10.70.0.0/16"]
    gw["VPN gateway<br/>active-active, BGP"]
    pe["Private endpoint"]
    dns["Private DNS zone"]
    st["Training images<br/>no public access, no keys"]
  end
  subgraph PEOPLE["Engineers"]
    eng["Engineer"]
    ca["Conditional Access<br/>MFA, report-only"]
    epa["Entra Private Access<br/>one app, TCP 8080"]
  end
  er["ExpressRoute<br/>(design only)"]
  vwan["Virtual WAN secured hub<br/>(design only)"]

  line --> dev
  dev == "IPsec tunnel 1" ==> gw
  dev == "IPsec tunnel 2" ==> gw
  gw --> pe --> st
  dns -. "name to private address" .-> pe
  eng --> ca --> epa -- "one port" --> line
  dev -. "main plant" .-> er -.-> vwan
```

## Trust boundaries
1. **Plant → internet → Azure.** IPsec with a fixed policy on both ends. The pre-shared key is the secret that matters.
2. **Plant network → storage.** A private address only. The line signs in as its own identity with one role.
3. **Engineer → plant.** Identity and policy first, then one app and one port. No route to the rest of the network.
4. **Not covered.** A compromised line computer can still upload, and whatever the cloud network allows is reachable over
   the tunnel. Add NSGs or a firewall for that (T1·06).

## Data plane and control plane
- **Data plane:** images over the tunnels; engineer sessions through the private network connector.
- **Control plane:** BGP between the gateways; Bicep for Azure resources; Microsoft Graph for Private Access.
