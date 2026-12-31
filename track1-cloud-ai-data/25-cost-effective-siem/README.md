# T1·25 · Building a Cost-Effective SIEM with Microsoft Sentinel

**A hospital group's SOC stopped collecting firewall logs to save money, and the breach went through the firewall.**
The fix keeps all of them in the cheap data lake tier and sends the severity 7+ slice to the analytics tier, where
rules can watch it. The daily cap stays on as an alarm, not a budget. Track 1.

- [Click-through guide](guide/click-through.md)
- [Break it](break-it.md)
- [Architecture pack](architecture/solution-report.md), with an [interactive report](architecture/solution-report.html)

**Status: run live on 2026-12-30 (pay-as-you-go test subscription), then torn down** ([read back](evidence/live-teardown.txt)).
`verify.ps1` finished with 0 FAIL ([output](evidence/live-verify.txt)). The config was exported first
([config](evidence/live-config.json)).

What the run showed:
- CEF lines arrived parsed in `CommonSecurityLog`, and only the severity 8 lines were copied to `FirewallAlerts_CL`
  ([before the fix](evidence/live-before-fix.txt), [after](evidence/live-after-fix.txt)).
- The analytics rule fired and raised incidents ([alerts](evidence/live-alerts.txt)).
- Table API `2025-07-01` accepted the switch to the lake plan; `2023-09-01` and `2025-02-01` refused it. The Azure
  portal then showed [Auxiliary / Lake, 2 years](guide/img/07b-lake-plan.png), and rows kept arriving.

Not proven or not run:
- The Defender **Tables** page still listed `CommonSecurityLog` as Analytics minutes after the switch. Why is not
  confirmed.
- No lake query, Sentinel MCP beat, Purview Audit search or Windows server.
- Only the Common Event Format solution was installed from Content hub.
- The daily cap was never reached, so its alert has not fired.
- The dollar figures below are calculated from list prices for a made-up volume, not billed.

> **COST** (list prices, East US 2, 2026-12-30)
> - Run in a **test subscription**. Two days of lab data is a few MB, so ingestion costs cents.
> - The forwarder VM and its public IP bill by the hour. The Windows server is **off by default**
>   (`EnableWindowsVm`). Tear down the same day.
> - A new Sentinel workspace gets 10 GB a day free for 31 days (analytics tier).
> - Connecting the workspace to the Defender portal is **tenant-wide**: check which workspace is primary first.

## What a month of firewall logs costs

For a made-up 50 GB a day, kept two years, once the retention has filled (`scripts/cost.ps1`):

| Design | Ingestion | Retention | Total a month |
|---|---|---|---|
| Everything in the analytics tier | $7,140 | $3,840 | **$10,980** |
| Data lake tier only | $225 | $140 | **$365** |

A lake-only table gets **no analytics rules or alerts**, and you pay per query (about $0.005 a GB scanned). That is why the severity 7+ events are also copied to `FirewallAlerts_CL` in the analytics tier.

## The build

| Step | Piece | Job | Hands on |
|---|---|---|---|
| 1 | Workspace, Sentinel, Reader role, 1 GB daily cap | Holds the SIEM | The place everything lands |
| 2 | Defender portal, Content hub (Common Event Format) | Where Sentinel is run, and its packaged content | Connector and tables |
| 3 | Forwarder VM, Azure Monitor Agent, one DCR | CEF and Syslog in; severity 7+ copied out | Raw logs and a short list |
| 4 | Windows security events DCR (optional VM) | Sign-ins and account changes | `SecurityEvent` |
| 5 | Azure Activity connector | Who changed what in Azure | `AzureActivity` |
| 6 | Custom table and Logs Ingestion API | A source with no connector: the device gateway | `DeviceGateway_CL` |
| 7 | Tiers and retention | Cheap for bulk, hot for the slice | Data lake or analytics |
| 8 | Analytics rule and cap-reached alert | Says when something happens, and when logs stop | An incident |
| 9 | Purview Audit in Defender XDR, Sentinel MCP (AI beat) | Query Microsoft 365 activity; let an agent query the lake | Answers for the analyst |

Not built here: playbooks and automation rules (T1·26).

## Run it

Needs Azure CLI (tested with 2.94.1, Bicep 0.49.2), Windows PowerShell 5.1 and Owner on a **test** subscription.

```powershell
az login
```

```powershell
./scripts/deploy.ps1
```

Then do guide step 2 in the portal, and:

```powershell
./scripts/send-logs.ps1
```

```powershell
./scripts/set-tier.ps1 -Design Expensive
```

```powershell
./scripts/cost.ps1
```

```powershell
./scripts/set-tier.ps1 -Design Lake
```

```powershell
./scripts/verify.ps1
```

```powershell
./scripts/teardown.ps1
```

`deploy.ps1 -WhatIf` previews the deployment (it still creates the empty resource group).
