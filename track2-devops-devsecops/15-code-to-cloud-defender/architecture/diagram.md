# T2·15 · Prioritising Code-to-Cloud Risk with Microsoft Defender for Cloud DevOps Security: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/15-code-to-cloud-defender/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: **run live on 2026-12-24 and 2026-12-27** ([evidence](../evidence/)). Defender linked every image to its repo, but didn't see that one app is public. The 12,000 alerts are made-up sample data.

```mermaid
flowchart LR
  subgraph GH["GitHub organization"]
    rec["quillon-recommender<br/>critical, never shipped"]
    sub["quillon-subtitles<br/>critical"]
    watch["quillon-watch<br/>high"]
    alerts["code alerts"]
    pr["⑥ infrastructure<br/>pull request"]
  end
  ship["① build<br/>writes the label"]
  subgraph AZ["Azure"]
    acr["container registry"]
    appS["subtitles app<br/>inside only"]
    appW["watch app<br/>next to viewer data"]
    dfc["② Defender for Cloud"]
  end
  net(("internet"))
  rank["③ ④ map and rank"]
  owner["⑤ the owner<br/>issue, draft, test"]

  watch --> ship --> acr --> appW
  sub --> ship
  acr --> appS
  net --> appW
  net -. "404" .-> appS
  rec --> alerts
  sub --> alerts
  watch --> alerts
  alerts --> rank
  appW -- "label: which repo?" --> rank
  rank --> owner --> watch
  dfc -- "connector: 3 repos" --> GH
  dfc -- "posture" --> appW
  pr -- "4 findings" --> alerts
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Internet → the watch app | visitors' words | a bound query (after the fix) |
| Internet → the subtitles app | nothing | internal ingress |
| GitHub build → Azure | a new image | one identity per app, for `main` only, no password |
| Defender → GitHub | code, alerts | a GitHub App, limited to three repos |
| Copilot Autofix → `main` | code nobody typed | a test, CodeQL, and a person |
