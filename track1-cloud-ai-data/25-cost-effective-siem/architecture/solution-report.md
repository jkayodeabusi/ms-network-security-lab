# T1·25 · Building a Cost-Effective SIEM with Microsoft Sentinel

**Solution report** · status: **run live on 2026-12-30, then torn down.**

| | |
|---|---|
| Company | Fernleigh, a hospital group (fictional) |
| Who asks | The head of security operations, after a breach that went through a firewall nobody was logging |
| The problem | firewall logs were switched off to save money |
| What must stay true | every firewall line is kept, the dangerous ones raise an incident, and someone hears if logging stops |
| Track and tags | Track 1 · SC-500 (Sentinel collection) |

## 1. The business scenario

The security team had one SIEM bill and one large source. They removed the large source. When an attacker later moved
data out through the firewall, there was nothing to search.

## 2. The design

1. A forwarder receives CEF and Syslog and runs the Azure Monitor Agent.
2. One collection rule sends every CEF line to `CommonSecurityLog` and copies severity 7 and above to
   `FirewallAlerts_CL`.
3. `CommonSecurityLog` sits on the lake plan for two years. `FirewallAlerts_CL` stays in analytics, where a scheduled
   rule watches it.
4. Azure Activity and a custom table bring in two more sources.
5. A daily cap protects against a runaway source, and an alert says when it has been reached.

[diagram.md](diagram.md) has the Mermaid version. `solution-report.html` is the interactive one.

## 3. Every service and its job

| Service | Its job at Fernleigh | What it stops | The one setting |
|---|---|---|---|
| Log forwarder and Azure Monitor Agent | receive Syslog and CEF | a blind spot for appliances | CEF and Syslog on different facilities |
| Data collection rule | keep all, copy the short list | paying analytics prices for routine lines | the second data flow's transformation |
| Lake plan on `CommonSecurityLog` | two years of every line | the missing log | plan `Auxiliary`, 730 days |
| `FirewallAlerts_CL` | the short list rules can read | a lake table that cannot alert | analytics plan |
| Sentinel scheduled rule | raise an incident | a finding nobody reads | every 5 minutes |
| Daily cap and its alert | say when collection stops | silent gaps | alert on `OverQuota` |
| Azure Activity setting | record subscription changes | quiet changes to logging | Administrative, Security, Policy |
| Custom table and Logs Ingestion API | a source with no connector | a system nobody can collect from | Monitoring Metrics Publisher on the rule |
| Sentinel MCP (not run) | let an agent query the lake | slow digging | Security Reader |

## 4. Cost

For a made-up 50 GB a day kept two years, at East US 2 list prices on 2026-12-30: analytics tier about **$10,980** a
month, lake about **$365** ([calculation](../evidence/live-cost.txt)). These are calculated, not billed. The short list
in analytics is extra and depends on how many lines are severity 7 or higher.

## 5. Exhibits

| | What was tested | Result |
|---|---|---|
| A | one stream, two outputs | live: only the severity 8 lines were copied ([evidence](../evidence/live-before-fix.txt)) |
| B | the expensive design | live: verify failed on the tier, and on two tables with no rows yet ([output](../evidence/live-verify-expensive.txt)) |
| C | the switch to the lake plan | live: Azure portal shows Auxiliary / Lake, 2 years ([screen](../guide/img/07b-lake-plan.png)) |
| D | the rule | live: incidents raised ([evidence](../evidence/live-alerts.txt)) |
| E | the full check | live: 0 FAIL ([output](../evidence/live-verify.txt)) |
| F | teardown | resource group, subscription setting and workspace read back gone ([output](../evidence/live-teardown.txt)) |

## 6. Decisions and limits

- [ADR-001](adr-001-keep-everything-watch-a-slice.md): keep everything, watch a slice.
- [Threat notes](threat-notes.md).
- Not run: a lake query, the Sentinel MCP beat, a Purview Audit search, Windows security events.
- The cap was never reached, so its alert has not fired.
- Right after the switch the Defender Tables page still said Analytics, while the Azure portal showed Auxiliary / Lake.
- Playbooks and automation rules belong to T1·26.
