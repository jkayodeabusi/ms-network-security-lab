# Click-through guide 

Each step matches a `// Step n` comment in `bicep/modules/`. Run `scripts/verify.ps1` afterwards either way.

| Step | Portal path | Set | Code |
|---|---|---|---|
| 1 | Storage accounts, your account, Settings, **Configuration** | Allow storage account key access **Disabled**; Allow Blob anonymous access **Disabled**; Default to Microsoft Entra authorization **Enabled** | `storage.bicep` |
| 1 | same account, Security + networking, **Networking** | Selected networks; add your IP | `storage.bicep` |
| 2 | Data storage, **Containers** | `uploads`, `ai-ingest`, `invoices`, all private | `storage.bicep`, `promote.ps1` |
| 3 | `invoices` container, **Access policy** | Add immutability policy, time-based, 1 day, leave unlocked | `storage.bicep` |
| 4 | `ai-ingest` container, **Access Control (IAM)** | Storage Blob Data Reader to `id-t112-ai-pipeline` | `storage.bicep` |
| 5 | Storage account, **Microsoft Defender for Cloud** | Enable on this account; malware scanning on upload, cap 1 GB; sensitive data threat detection on (paid) | `storage.bicep` |
| 6 | Key vaults, your vault, **Access configuration**, **Networking**, **Properties** | Azure role-based access control; selected networks with trusted services; purge protection on | `keyvault.bicep` |
| 7 | SQL servers, your server, Settings, **Microsoft Entra ID** | Set admin; **Support only Microsoft Entra authentication** | `sql.bicep` |
| 8 | SQL server, Security, **Transparent data encryption** | Customer-managed key, `sql-tde` | `sql.bicep` |
| 9 | SQL server, Security, **Auditing** | On, destination Log Analytics | `sql.bicep` |
| 10 | SQL server, **Microsoft Defender for Cloud** | Enable for this server (paid) | `sql.bicep` |
| 11 | Microsoft Defender for Cloud, **Environment settings**, subscription | Key Vault plan **On** (paid, every vault in the subscription; note the old value first) | `deploy.ps1` |
| 12 | Microsoft Defender for Cloud, **Cloud Security Explorer** / Recommendations | Look for exposed-secret findings (needs Defender CSPM; portal only, results can take a day) | read only |

Screenshots were taken on 2026-12-30 from the lab the code deployed, not by clicking these steps by hand. **No shot
yet** for step 3 (immutability), step 4 (the role assignment) and step 12 (secret findings): the first two lists did not
render in the capture browser. `scripts/verify.ps1` and `evidence/` cover step 3.

## Step 1 · Configuration

![Step 1 · Configuration](img/01-configuration.png)

## Step 1 · Networking

![Step 1 · Networking](img/01b-networking.png)

## Step 2 · Containers

![Step 2 · Containers](img/02-containers.png)

## Step 5 · Defender for Storage

![Step 5 · Defender for Storage](img/05-defender-storage.png)

## The result · the infected upload's tags

![The result · the infected upload's tags](img/upload-tags.png)

## The result · the alert

![The result · the alert](img/alert.png)

## Step 6 · Access configuration

![Step 6 · Access configuration](img/06-vault.png)

## Step 6 · Vault firewall

![Step 6 · Vault firewall](img/06b-vault-networking.png)

## Step 7 · Entra-only

![Step 7 · Entra-only](img/07-entra-admin.png)

## Step 8 · TDE with our key

![Step 8 · TDE with our key](img/08-tde.png)

## Step 9 · Auditing

![Step 9 · Auditing](img/09-auditing.png)

## Step 10 · Defender for SQL (free trial banner)

![Step 10 · Defender for SQL (free trial banner)](img/10-defender-sql.png)

## Step 11 · Defender plans (Containers and AI Services are not part of this lab)

![Step 11 · Defender plans (Containers and AI Services are not part of this lab)](img/11-plans.png)
