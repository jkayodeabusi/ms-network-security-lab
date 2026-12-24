# T2·11 · Stopping Leaked Secrets with GitHub Secret Scanning and Push Protection: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/11-secret-scanning-push-protection/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: **run live on 2026-12-24** in a test organization, 9 PASS ([evidence](../evidence/)). ⑦ is paid and was never run.

```mermaid
flowchart LR
  dev["Developer or agent<br/>git push"]
  subgraph GH["GitHub · marigold-payouts"]
    pp["④ Push protection<br/>known formats"]
    hist["① Every commit<br/>every branch"]
    scan["② Secret scanning<br/>reads the history"]
    gate["⑤ house-keys check<br/>our own format"]
    alert["Alert"]
  end
  rev["⑦ Second person<br/>delegated bypass · paid"]
  own["③ Key owner<br/>rotate, prove 401"]
  desk["The company that<br/>issues the key"]
  sec["Actions secret<br/>PAYOUT_KEY"]
  thief["Anyone who cloned"]

  dev --> pp
  pp -. "refused" .-x dev
  pp -- "clean" --> hist --> scan --> alert --> own --> desk
  own -- "new key" --> sec
  hist --> gate --> alert
  dev == "⑥ it's used in tests" ==> hist
  dev -. "asks" .-> rev -.-> pp
  thief -- "old key" --x desk
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Laptop → GitHub | every commit in the push | push protection |
| Blocked person → "allow" | a reason | on the free plan: only their word. Paid: a reviewers' team |
| Private → public | the **whole history** | secret scanning on the day it goes public |
| Repo → payment partner | the payout key | an Actions secret, rotated when it leaks |
