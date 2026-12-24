# T2·04 · Designing a Secure DevOps Platform on GitHub Enterprise and Azure DevOps: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/04-secure-devops-platform-design/architecture/solution-report.html). Pick a decision or a bad day, or play the story.

> Status: a design, checked 2026-12-24. Nothing here is deployed.

```mermaid
flowchart LR
  subgraph ID["Entra ID"]
    entra["Users and groups"]
    pim["④ Owner on request<br/>PIM"]
  end
  subgraph GH["① GitHub Enterprise Cloud · managed users"]
    ent["③ Enterprise ruleset<br/>the floor"]
    plat["② platform org<br/>rules as files"]
    prod["② products org"]
    pay["② payments org"]
  end
  subgraph ADO["① Azure DevOps"]
    boards["Azure Boards"]
    pipes["Release pipelines"]
  end
  subgraph ISO["① Isolated network"]
    ghes["GitHub Enterprise Server"]
    run["Self-hosted runners"]
    ilog["Local log server"]
  end
  glass["④ Setup user +<br/>recovery codes"]
  sen["⑤ Microsoft Sentinel<br/>owners can't change it"]

  entra -- "SCIM" --> GH
  pim -- "2 hours, approved" --> ent
  plat -- "pull request, then applied" --> ent
  ent --> prod & pay
  boards <-- "app, selected repos" --> prod
  pipes -- "app, selected repos" --> prod
  pipes -. "not installed" .-> pay
  ghes --> run
  ghes --> ilog
  glass -. "Entra down" .-> ent
  GH -- "audit stream" --> sen
  ADO -- "audit stream" --> sen
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Entra → GitHub | accounts and groups | provisioning; owner group on request |
| Azure DevOps → GitHub | builds and work item links | apps on selected repositories |
| Cloud → isolated network | approved actions and updates, by hand | reviewed and signed for; no GitHub Connect |
| Platform owners → evidence | nothing | separate subscription, read at most |
