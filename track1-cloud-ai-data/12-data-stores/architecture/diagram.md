# T1·12 · Securing Azure Storage, SQL and Key Vault: architecture

**Interactive version:** `solution-report.html` in this folder. Pick a path or a phase, or play the story.

> Status: run live on 2026-12-30, then torn down.

```mermaid
flowchart LR
  seller["Seller<br/>uploads a product image"]
  leak["Leaked link<br/>SAS, one year"]
  subgraph SUB["Test subscription · rg-t112-datastores"]
    store["① Storage account<br/>Entra only, firewall"]
    up["② uploads<br/>quarantine"]
    scan["⑤ Defender for Storage<br/>malware scan"]
    gate["② The gate<br/>clean only"]
    ai["④ ai-ingest<br/>what the AI reads"]
    inv["③ invoices<br/>immutable"]
    vault["⑥ Key Vault<br/>RBAC, firewall, purge protection"]
    sql["⑦⑧ Azure SQL<br/>Entra only, our TDE key"]
    law["⑨ Log Analytics"]
    dsql["⑩ Defender for SQL"]
    dkv["⑪ Defender for Key Vault"]
  end

  seller --> store --> up --> scan -- "verdict tag" --> gate --> ai
  leak -. "✗ 403" .-> store
  store --- inv
  vault -- "encryption key" --> sql -- "audit" --> law
  store -- "logs" --> law
  dsql -. watches .-> sql
  dkv -. watches .-> vault
```

## Trust boundaries
1. **Seller → storage.** Every upload is untrusted until a scanner has said otherwise.
2. **uploads → ai-ingest.** The only door to the AI. It opens on the verdict *No threats found* and nothing else.
3. **Holder of a link → storage.** With Shared Key off, a link signed with the account key is worthless.
4. **SQL → Key Vault.** The server's own identity may use one key to wrap and unwrap. It can't manage the vault.
