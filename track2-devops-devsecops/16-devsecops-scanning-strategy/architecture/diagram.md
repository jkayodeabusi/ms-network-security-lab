# T2·16 · Designing a DevSecOps Scanning Strategy: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/16-devsecops-scanning-strategy/architecture/solution-report.html). Pick a path or a bad day, or play the story.

> Status: a design, checked 2026-12-24. Nothing here is deployed.

```mermaid
flowchart LR
  dev["Developer or AI agent"] --> ed["Editor<br/>hints"]
  ed --> push{"Push<br/>a real key?"}
  push -- "yes" --> stop1["STOP"]
  push -- "no" --> pr{"Pull request<br/>new? serious? sure? fixable now?"}
  pr -- "four times yes" --> stop2["STOP + a proposed fix"]
  pr -- "no" --> rep["REPORT<br/>an owner and a date"]
  pr --> main["main"] --> dep["Deploy<br/>who built it?"] --> run["Running<br/>new advisories, drift"]
  run --> rep
  stop2 -. "not now" .-> ex["Exception<br/>90 days, a second person"]
  ex --> rep
  rep --> num["Five numbers<br/>every month"]
  num -. "change the rules" .-> pr
```

## The rules in one table

| What | Stops | Reports |
|---|---|---|
| Secrets | at the push | old ones: change the key first |
| Code | new, high or critical, trusted rule | everything else, with a date |
| Packages | new, with a high or critical advisory | old ones, through Dependabot (T2·13) |
| Cloud settings | new, high or critical, trusted rule | everything else |
| The deploy | no proof of the build | — |
| What's running | never: it's already running | with the shortest dates |
