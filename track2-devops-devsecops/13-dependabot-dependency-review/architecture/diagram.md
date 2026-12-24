# T2·13 · Securing Open Source Dependencies with Dependabot and Dependency Review: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/13-dependabot-dependency-review/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: **run live on 2026-12-24** in a test organization, 12 PASS ([evidence](../evidence/)). The repo is archived.

```mermaid
flowchart LR
  pm2["pm2 4.5.1<br/>you chose this"] --> si["systeminformation 4.34.5<br/>you didn't"]
  subgraph REPO["larkmoor-dispatch"]
    lock["lock files<br/>681 packages"]
    main["main"]
  end
  subgraph GH["GitHub"]
    graph1["① dependency graph"]
    al["① 333 alerts"]
    sbom["③ SBOM"]
    bot["⑤ Dependabot updates"]
    rev["④ dependency review"]
    gate["④ ruleset"]
  end
  kev["② CISA's list + EPSS"]
  ai["⑥ an assistant's package"]
  legal["Legal"]

  si --> lock --> graph1 --> al
  graph1 --> sbom --> legal
  kev --> al
  al -- "today: 10" --> bot --> rev --> gate --> main
  legal -- "exceptions" --> rev
  ai --> rev
  ai == "⑦ warn-only: true" ==> main
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| A public registry → your repo | code by strangers, and the packages *they* chose | the lock file, dependency review |
| Dependabot → `main` | an update nobody typed | the same gate as for people |
| An AI assistant → `main` | a package name and a version from its memory | the same gate as for people |
| A finder → you | a hole in your code | private vulnerability reporting |
