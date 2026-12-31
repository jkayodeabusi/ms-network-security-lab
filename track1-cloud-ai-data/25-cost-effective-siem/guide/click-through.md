# T1·25 click-through

The same build in the portals. Each step names the code that does it. The screenshots are from the live run of
2026-12-30. Step 4 has none: the Windows server was not built.

## Step 1 · Workspace, Sentinel, cap and role (`bicep/modules/workspace.bicep`)
1. Azure portal: search **Log Analytics workspaces** > **Create**: `law-t125-fernleigh` in `rg-t125-fernleigh`, East US 2.
2. Search **Microsoft Sentinel** > **Create** > pick the workspace > **Add**.
3. Workspace > **Usage and estimated costs** > **Daily cap** > On, 1 GB.
4. Resource group > **Access control (IAM)** > **Add role assignment** > **Microsoft Sentinel Reader** > yourself.

![Daily cap on, 1 GB a day](img/01a-daily-cap.png)

## Step 2 · Defender portal and Content hub (portal only here)
1. security.microsoft.com > **System** > **Settings** > **Microsoft Sentinel** > **Connect a workspace** (new
   workspaces may already be connected). Check which workspace is **Primary** before changing anything.

![Workspace connected to Defender and shown as Primary](img/02a-connected.png)
2. **Microsoft Sentinel** > **Content management** > **Content hub** > **Common Event Format** > **Install**.
   Optional: **Syslog**, **Windows Security Events** and **Azure Activity** (not installed in the live run).

![Common Event Format installed from Content hub](img/02b-content-hub.png)

## Step 3 · Syslog and CEF through the forwarder (`collection.bicep`, `hosts.bicep`)
1. Create an Ubuntu 24.04 VM `vm-t125-fwd` with no inbound ports.
2. Sentinel > **Configuration** > **Data connectors** > **Common Event Format (CEF) via AMA** > **Create data
   collection rule** > pick the VM > facility `LOG_LOCAL4`, level Info.
3. **Syslog via AMA**: same, facilities `auth`, `authpriv`, `daemon`, level Warning. Never the same facility as CEF.
4. The split to `FirewallAlerts_CL` is a second data flow with a transformation: code only in this lab.

After the deployment, both connectors show in Sentinel and the rule lists two CEF data flows:

![Data connectors in the lab workspace](img/03a-data-connectors.png)

![dcr-t125-linux data sources](img/03b-collection-rule.png)

## Step 4 · Windows security events (optional, `EnableWindowsVm`)
Sentinel > **Data connectors** > **Windows Security Events via AMA** > rule > pick the server > **Custom** > XPath
`Security!*[System[(EventID=4624 or EventID=4625 or EventID=4672 or EventID=4720)]]`.
For many servers, Windows Event Forwarding collects on one and the agent reads `ForwardedEvents` there.

## Step 5 · Azure Activity (`scripts/deploy.ps1`)
Azure portal: **Monitor** > **Activity log** > **Export Activity Logs** > **Add diagnostic setting** > Administrative,
Security, Policy > send to the workspace.

![The t125-activity diagnostic setting](img/05a-activity-export.png)

## Step 6 · Custom table (`workspace.bicep`, `collection.bicep`, `send-logs.ps1`)
Workspace > **Tables** > **Create** > **New custom log (Direct Ingest)** > `DeviceGateway_CL` with columns
`TimeGenerated`, `DeviceId`, `Ward`, `Event`. Give yourself **Monitoring Metrics Publisher** on its rule.

![The two custom tables](img/06a-custom-tables.png)

## Step 7 · Tiers and retention (`scripts/set-tier.ps1`)
Defender portal > **Microsoft Sentinel** > **Configuration** > **Tables** > `CommonSecurityLog` > **Data retention
settings** > **Data lake tier**, retention 2 years. Leave `FirewallAlerts_CL` in the analytics tier.

The expensive design, before the fix:

![CommonSecurityLog in the analytics tier for 2 years](img/07a-analytics-two-years.png)

In the live run the change was made with `set-tier.ps1`. The Defender page still said Analytics minutes later; the
Azure portal (workspace > **Tables**) showed the lake plan:

![CommonSecurityLog on Auxiliary / Lake for 2 years](img/07b-lake-plan.png)

## Step 8 · Rule and cap alert (`detection.bicep`)
1. Sentinel > **Analytics** > **Create** > **Scheduled query rule** on `FirewallAlerts_CL`, every 5 minutes.
2. Azure Monitor alert rule on the workspace, query
   `_LogOperation | where Category == "Ingestion" and Detail has "OverQuota"`, severity 1.

![The scheduled analytics rule, enabled](img/08a-rule.png)

![Incidents raised by the rule](img/08b-incidents.png)

The other incidents in this list come from earlier labs in the same tenant.

## Step 9 · Purview Audit and the AI beat (portal only)
1. Defender portal > **Audit** (security.microsoft.com/auditlogsearch) > search the last day. Auditing must be on.
2. **Data lake exploration** > query `CommonSecurityLog` in the lake.
3. Optional: add the Sentinel MCP data exploration server `https://sentinel.microsoft.com/mcp/data-exploration` to
   VS Code and ask which internal address sent the most outbound traffic. Needs Security Reader. Lake queries bill
   per GB scanned. The agent reads and proposes; a person decides.

The search page (no search was run in the lab):

![Audit search](img/09a-audit-search.png)
