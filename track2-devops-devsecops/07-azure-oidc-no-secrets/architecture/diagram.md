# T2·07 · Deploying to Azure from GitHub Actions Without Secrets Using OIDC: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/07-azure-oidc-no-secrets/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: run live on 2026-12-24, all checks PASS, Azure torn down ([evidence](../evidence/)). Flexible credentials (the break-it) are a preview.

```mermaid
flowchart LR
  subgraph GH["GitHub organization"]
    subgraph R1["fernmoor-claims-assistant"]
      wf["⑤ deploy.yml<br/>main"]
      branch["③ deploy.yml<br/>from quick-fix"]
      noenv["② workflow with<br/>no environment"]
      gate["① Environment: production<br/>main only · reviewer · timer"]
    end
    subgraph R2["fernmoor-playground"]
      other["④ environment: production<br/>created empty, no rules"]
    end
    oidc["GitHub OIDC<br/>signed subject"]
  end
  subgraph AZ["Azure resource group"]
    fic["② Federated credential<br/>one repo + one environment"]
    dep["Deploy identity<br/>one app, one vault"]
    app["④ Claims assistant<br/>container app"]
    appid["App identity"]
    kva["③ App vault<br/>ai-endpoint"]
    kvp["③ Pipeline vault<br/>demo-canary"]
  end

  wf --> gate --> oidc --> fic --> dep -- "release" --> app
  branch -. "blocked by GitHub" .-> gate
  noenv -. "AADSTS700213" .-> fic
  other -. "AADSTS700213" .-> fic
  dep --> kvp
  app --> appid --> kva
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Branch → environment | a request to run a job | branch rule, reviewer, timer. Checked by GitHub before the job starts |
| GitHub → Entra | a signed token with a subject | exact match on repo, repo ID and environment |
| Pipeline → Azure resources | a short-lived token | one role on one app, one role on one vault |
| App → its config | a Key Vault read | the app's own identity. The pipeline has no role on that vault |
