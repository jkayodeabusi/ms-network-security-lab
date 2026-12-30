# T1·12 · Securing Azure Storage, SQL and Key Vault with Entra Auth and Microsoft Defender

**Solution report** · status: **run live on 2026-12-30, then torn down.**

| | |
|---|---|
| **Company** | Pennyloft Market, an online marketplace (fictional) |
| **Who asks** | The head of marketplace, after a year-long link to an invoice turns up in a chat |
| **The problem** | strangers' files feed an AI, and one leaked link opens an invoice for a year |
| **What must stay true** | no unscanned file reaches the AI, and no copied key opens a store |
| **Track and tags** | Track 1 · Block C · Data · SC-500 |

## Before and after
| | Before | After |
|---|---|---|
| Storage sign-in | account key | Entra ID only |
| A year-long link | works (HTTP 200) | refused (HTTP 403) |
| A seller's upload | read by the AI at once | quarantined, scanned, promoted only if clean |
| SQL sign-in | password | Entra only |
| Database encryption key | Microsoft's | ours, in Key Vault |
| Who did what | nobody can say | audit and logs in Log Analytics |

## Every service and its job
| Service | Its job | What it stops | The one setting |
|---|---|---|---|
| Storage account | hold the files | a leaked key or link | `allowSharedKeyAccess: false` |
| Defender for Storage | scan each upload | the infected file | the monthly GB cap |
| The gate | move clean files on | a file nobody passed | promote only *No threats found* |
| Immutable container | keep invoices | edits and deletes | retention period |
| Key Vault | hold the TDE key | loss or theft of the key | purge protection |
| Azure SQL | hold the orders | password sign-in | Entra-only authentication |
| Log Analytics | keep the trail | "we can't tell" | auditing on the server |
| Defender for SQL and Key Vault | raise alerts | quiet misuse | the plan is on |

## What the live run showed
15 PASS, 0 FAIL. One upload promoted, one held as *Malicious*, with a High alert. With scanning off and the gate
relaxed, the unscanned test file reached `ai-ingest` and two checks failed; both passed again after the restore.

## Limits
No AI model, no event-driven gate, no private endpoints, and no simulated attack on SQL or Key Vault. The rebuild from an
empty subscription has not been run. See [diagram.md](diagram.md), [threat-notes.md](threat-notes.md) and
[the decision record](adr-001-fail-closed-gate.md).
