# T2·08 · Zero-Downtime Azure App Deployments with Slots, Feature Flags and Release Gates: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/08-zero-downtime-deployments/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: built and checked offline on 2026-12-24 ([evidence](../evidence/)). **Not deployed yet.**

```mermaid
flowchart LR
  subgraph GH["GitHub · tiffinlane-checkout"]
    rel["⑤ release.yml"]
    gate["④ Gate<br/>gate.json decides"]
    roll["⑥ rollout.yml"]
    con["⑦ contract.yml<br/>a person approves"]
    panic["⑨ panic-swap.yml<br/>break-it"]
  end
  subgraph ST["Deployment stack · denyDelete"]
    db["Orders table<br/>old + new column"]
    stg["② Staging slot"]
    warm["③ Warm-up<br/>/ready must say 200"]
    prod["Production slot"]
    flag["⑥ App Configuration<br/>new-checkout"]
    alert["② Alert: 5xx"]
  end
  cust["Customers"]

  rel -- "1 add column" --> db
  rel -- "2 new build" --> stg
  stg -- "3 answers" --> gate
  gate -- "4 swap" --> warm --> prod
  prod -. "swap back" .-> stg
  roll --> flag --> prod
  con -. "only when no v1 is left" .-> db
  panic -.-> warm
  cust --> prod --> alert
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Repo → Azure | a short-lived token | `main` only, one environment, Website Contributor on one app (T2·07) |
| Staging → production | a build | the pipeline's gate, then App Service's own warm-up check |
| Deployed → released | a feature | a flag: group, percentage, off switch |
| Pipeline → data | a schema change | releases only add; removal is separate and approved |
| People → resources | a delete | the stack's deny settings, for Owners too |
