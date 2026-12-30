# T1·12 · Securing Azure Storage, SQL and Key Vault with Entra Auth and Microsoft Defender

**A marketplace takes "product images" from strangers, keeps orders in SQL and payment keys in Key Vault.** A seller's
upload must not reach the product-description AI until a scanner has passed it, and a leaked year-long link must stop
working. Track 1 · Block C.

- [Click-through guide](guide/click-through.md)
- [Break it](break-it.md)
- [Architecture pack](architecture/solution-report.md) and the interactive report `architecture/solution-report.html`

**Status: run live on 2026-12-30** in a test subscription. The portal screenshots are in the guide (steps 3, 4 and 12 have none). Rebuilt with `run-lab.ps1` against the
same resources (0 FAIL), then torn down the same day. A second build from an empty subscription has not been run. Real output is in `evidence/`.

| Test | Result |
|---|---|
| Two uploads, one with the harmless antivirus test string | `No threats found` promoted, `Malicious` held |
| Defender alert | *Malicious blob uploaded to storage account*, High |
| Year-long SAS | HTTP 200 with Shared Key on, HTTP 403 with it off |
| Scanning off, strict gate | new files HELD (no verdict) |
| Scanning off, relaxed gate | the unscanned test file reached `ai-ingest`; verify showed 2 FAIL |
| After restore | 0 FAIL |

> **COST**
> - Run in a **test subscription**. Azure SQL Basic bills by the hour (about 5 USD a month if left on).
> - Paid Defender plans are **off by default**: Storage (about 10 USD a month per account, plus 0.15 per GB scanned),
>   SQL (about 15 a month per server), Key Vault (**subscription-wide**). Prices: East US list, 2026-12-30.
> - The malware scanning cap is 1 GB a month.
> - Run `teardown.ps1` the same day. The vault has purge protection, so its name stays soft-deleted for 7 days.

## The build

| Step | Control | What it stops | Hands on |
|---|---|---|---|
| 1 | Storage: Shared Key off, firewall, no public access | A leaked account or service SAS | Entra tokens only |
| 2 | `uploads` to `ai-ingest` gate | A file nobody has passed reaching the AI | Clean files only |
| 3 | Immutable `invoices` | Changing or deleting an invoice | |
| 4 | AI identity reads `ai-ingest` only | The AI reading the quarantine or invoices | |
| 5 | Defender for Storage malware scanning | The infected upload | A scan verdict the gate reads |
| 6 | Key Vault: RBAC, firewall, purge protection | Keys read or destroyed | The SQL encryption key |
| 7 to 9 | SQL: Entra-only, TDE with our key, auditing | Password theft; unaudited access | Logs to Log Analytics |
| 10, 11 | Defender for SQL and Key Vault | Unusual access going unnoticed | Alerts |

## Run it

Needs Azure CLI (tested with 2.94.1, Bicep 0.49.2), Windows PowerShell 5.1, and Owner on a **test** subscription.

```powershell
az login
```

For the full story, create `scripts/config.local.psd1` (git-ignored). Without it the paid plans stay off, nothing is
scanned and the gate holds every file.

```powershell
"@{ EnableDefenderStorage = `$true; EnableDefenderSql = `$true; EnableDefenderKeyVault = `$true }" | Set-Content scripts/config.local.psd1
```

```powershell
./scripts/run-lab.ps1 -UseEicar
```

Then look around, follow [break-it.md](break-it.md), and tear down:

```powershell
./scripts/teardown.ps1
```

One step at a time instead: `deploy.ps1` (`-WhatIf` to preview), `upload.ps1`, `promote.ps1`, `verify.ps1`,
`leaked-sas.ps1`. If a region refuses new SQL servers, change `SqlLocation` in `scripts/config.psd1`.

## What is not built

- **No AI model.** `ai-ingest` and its identity stand for the product-description pipeline.
- **No automation on the gate.** `promote.ps1` stands in for a function started by the scanner's Event Grid event.
- **Index tags aren't tamper-resistant** (Microsoft says so). Only the operator identity here can write them; a production
  gate should act on the Event Grid result.
- Private endpoints (see the networking episodes), the AES-256 TDE protector (needs a Premium vault), Defender CSPM
  secret scanning (portal look only, guide step 12).
