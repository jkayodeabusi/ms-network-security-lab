# T1·25 · architecture

**Interactive version:** `solution-report.html` in this folder.

> Status: run live on 2026-12-30, then torn down. The firewall, its log lines and the device gateway are simulated.

```mermaid
flowchart LR
  fw["Edge firewall<br/>(simulated)"]
  dev["Device gateway<br/>(simulated)"]
  subgraph SUB["Test subscription · rg-t125-fernleigh"]
    fwd["③ Log forwarder<br/>Azure Monitor Agent"]
    dcr["③ Data collection rule"]
    act["⑤ Azure Activity"]
    subgraph LAW["law-t125-fernleigh + Microsoft Sentinel"]
      lake["⑦ CommonSecurityLog<br/>lake plan, 2 years"]
      hot["⑦ FirewallAlerts_CL<br/>analytics"]
      other["⑤⑥ AzureActivity<br/>DeviceGateway_CL"]
      rule["⑧ Scheduled rule"]
    end
    cap["⑧ Daily cap alert"]
  end
  soc["⑨ Analyst · Defender portal"]
  mcp["⑨ Sentinel MCP (not run)"]
  fw -- "CEF" --> fwd --> dcr
  dcr -- "every line" --> lake
  dcr -- "severity 7+" --> hot
  act --> other
  dev -- "Logs Ingestion API" --> other
  hot --> rule -- "incident" --> soc
  cap -- "logs stopped" --> soc
  soc -. "asks" .-> mcp -. "queries" .-> lake
```
