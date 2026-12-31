# Click-through: the same build in the portal

Step numbers match the code. The screenshots are from the live run, with account details and IDs hidden. Sentinel is
moving to the Defender portal, so some pages are shown there.

1. **Sentinel workspace** (`siem.bicep`). Azure portal → search **Microsoft Sentinel** → **Create** → new workspace
   `law-t126-fernleigh` in `rg-t126-fernleigh` → **Add**.

   ![Sentinel workspace overview](img/01-sentinel-workspace.png)

2. **Table and collection rule** (`siem.bicep`). Workspace → **Tables** → **Create** → new custom log `Response_CL`,
   direct ingestion. Code only is simpler here: the portal wants a sample file.

   ![The custom table](img/02-custom-table.png)

3. **Analytics rule** (`siem.bicep`). Sentinel → **Configuration** → **Analytics** → **Create** → **Scheduled query
   rule**. Map Account (Name, UPNSuffix) and Host (HostName). Event grouping: **Trigger an alert for each event**.
   Incident grouping: off.

   ![The enabled analytics rule](img/03-analytics-rule.png)

4. **Devices** (`devices.bicep`). **Virtual machines** → three small Ubuntu VMs, no public IP, one network security
   group each.

   ![One of the three devices](img/04-devices.png)

5. **Playbook** (`playbook.bicep`, `playbook/gen.py`). Sentinel → **Automation** → **Create** → **Playbook with incident
   trigger**, system-assigned managed identity. Add the actions in the order of `gen.py`.

   ![The playbook in the designer](img/05-playbook-designer.png)

6. **Authorise the mail connection** (portal only). Resource group → `office365-t126` → **Edit API connection** →
   **Authorize** → sign in with the mailbox that should send the request → **Save**.

   ![The mail connection, Connected](img/06-mail-connection.png)

7. **Permissions** (`playbook.bicep`, `deploy.ps1`). Workspace → **Access control (IAM)** → Microsoft Sentinel Responder
   for the playbook. Each device rule list → Network Contributor. Resource group → Microsoft Sentinel Automation
   Contributor for **Azure Security Insights**. The Graph permission `User.RevokeSessions.All` has no portal page for a
   managed identity: use `deploy.ps1`.

   ![Network Contributor on the MRI rule list only](img/07-permissions.png)

8. **Automation rule** (`playbook.bicep`). Sentinel → **Automation** → **Create** → **Automation rule** → trigger: when
   incident is created → condition: analytics rule name is `T1-26 Intrusion signal` → action: run playbook.

   ![The automation rule](img/08-automation-rule.png)

## What you should see

Each signal becomes an incident.

![Incidents from the lab rule](img/09-incidents.png)

A device that is isolated has a deny rule at priority 100.

![The quarantine rule](img/10-quarantine-rule.png)
