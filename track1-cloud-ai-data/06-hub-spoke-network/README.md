# T1·06 · Building a Secure Azure Hub-and-Spoke Network with Virtual Network Manager and Azure Firewall

**Track 1 · Block B · Network.** The video: the same title, on SecureTechWithJKA.

**Status: the live run did not succeed (2026-12-30).** Azure Firewall Basic failed to create with Azure's `InternalServerError`, in Sweden Central and in East US 2, and we haven't found the cause. So nothing here is proven on Azure: `verify.ps1` and the break-it have not run live. The Bicep compiles and the scripts pass against canned answers (`evidence/offline-checks.txt`). What happened is in [`evidence/live-run.txt`](evidence/live-run.txt). The lab was torn down, except one firewall policy that Azure still refuses to delete (it has no firewall and nothing else is left). Screenshots and the architecture pack are still to do.

- [Click-through guide](guide/click-through.md)
- [Break it](break-it.md)

> **COST**
> Everything on costs about **USD 0.80 an hour** (about 19 a day): Azure Firewall Basic 0.395, DNS Private Resolver about 0.25, NAT Gateway 0.045, Virtual Network Manager 0.06, VMs and IPs the rest.
> All `Enable*` switches are **off** by default. Turn them on for a run and tear down the same day.
> Test subscription only.

## The problem

Brackmoor Castings (fictional) is moving out of its data centre. 30 app teams each want their own network. One of them opens SSH and RDP from anywhere on a test server.

So: **how do 30 networks connect, how does traffic leave, and who can say no to all of them at once?**

## What hands off to what

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | IP plan and subnets | No overlap with the data centre | Addresses that can be connected |
| 2 | Virtual Network Manager | Hub-and-spoke peerings, plus a deny an NSG can't undo | A topology and a guard rail |
| 3 | VNet peering | Spokes reach the hub (and its gateway, if there is one) | A path to the shared services |
| 4 | Route table and Azure Firewall | Every packet leaves through one checkpoint | One place to allow and log |
| 5 | NAT Gateway on the firewall subnet | One known address on the way out | Something a partner can allow-list |
| 6 | Private DNS zone and DNS Private Resolver | Internal names, also for on-premises | Names instead of addresses |
| 7 | Network Watcher | Next hop, IP flow verify, VNet flow logs | Proof |

This lab shows two spokes; the design is for 30.

## Run it

```powershell
# 1. Create scripts/config.local.psd1 (git-ignored):
#    @{ SubscriptionId='...'; EnableFirewall=$true; EnableNat=$true; EnableResolver=$true; EnableVms=$true; EnableFlowLogs=$true }
az login
.\scripts\deploy.ps1 -WhatIf
.\scripts\deploy.ps1
.\scripts\verify.ps1
# 2. Break it (break-it.md), put it back, clean up
.\scripts\teardown.ps1
```

**Roles:** Owner of the test subscription. No Entra licence is needed.

If your subscription has no quota for `Standard_B2ats_v2`, set `VmSize` in `config.local.psd1` to a size it has, such as `Standard_F1als_v7`.

## Limits

- **No gateway and no real data centre.** `UseHubGateway` stays off, so gateway transit is explained, not run.
- **"RDP" is a Linux VM listening on 3389.** The rules act on the port.
- **Two spokes, static group members.** At 30 teams, use dynamic membership (Azure Policy).
- **Security admin rules skip the firewall, Bastion and gateway subnets.**
