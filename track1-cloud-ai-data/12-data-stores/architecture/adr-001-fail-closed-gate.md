# ADR-001: A file reaches the AI only on a clean verdict

**Status:** accepted · **Episode:** T1·12 · **Date:** 2026-12-30

## Context
Sellers upload files the marketplace didn't make. A product-description AI reads them. Scanning is asynchronous, and it
can be off, capped or failing.

## Decision: what does the gate do when there is no verdict?
| | A. Block only *Malicious* | B. Wait, then let it through | C. Promote only *No threats found* (chosen) |
|---|---|---|---|
| Scanning off or cap reached | everything passes | everything passes, later | nothing passes |
| Sellers' uploads get stuck | no | briefly | yes, until scanning is back |
| Seen on the live run | the unscanned test file reached `ai-ingest` | not built | held |

**C.** A stuck queue is a problem someone notices. A passed file is not.

## Also decided
- **Shared Key off**, so there are no account or service SAS links to leak. A user delegation SAS still works and lasts
  at most 7 days. Stored access policies don't apply to it.
- **RSA 3072 TDE protector in a Standard vault**, to keep the lab cheap. Microsoft now recommends AES-256, which needs
  Premium or Managed HSM.

## Consequences
- The gate's owner needs an alert for files that stay held.
- A blob index tag isn't tamper-resistant. A production gate should act on the scanner's Event Grid result.
