# T1·09 · Removing public access to Azure PaaS: architecture

**Interactive version:** `solution-report.html` in this folder. Pick a path or a phase, or play the story.

> Status: run live on 2026-12-30, then torn down.

```mermaid
flowchart LR
  scanner["Scanner<br/>anonymous request"]
  subgraph SUB["Test subscription · rg-t109-oakvane"]
    app["Company app VM<br/>snet-probe"]
    dns["③ Private DNS zones"]
    pe["② Private endpoints<br/>10.20.2.x"]
    sep["④ Service endpoint policy<br/>our account only"]
    subgraph NSP["⑥ Network security perimeter"]
      store["① Storage account"]
      vault["① Key Vault"]
    end
    sql["① Azure SQL"]
    search["⑦ AI Search"]
    pls["⑤ Private Link service"]
    api["Scoring API"]
  end
  other["Someone else's<br/>storage account"]
  hosp["Hospital network<br/>same IP range"]

  scanner -. "✗ 403" .-> store
  app -- "usual name" --> dns
  app --> pe
  pe --> store
  pe --> sql
  pe --> vault
  app --> sep -. "✗ 403" .-> other
  search -- "shared private link" --> store
  hosp -- "private endpoint, approved by a person" --> pls --> api
```
