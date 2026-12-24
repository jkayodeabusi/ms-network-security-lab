# T2·10 · Designing Pipeline Trust Boundaries for GitHub Actions and Azure Pipelines: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/10-pipeline-trust-boundaries/architecture/solution-report.html). Pick a line or a bad day, or play the story.

> Status: a design, checked 2026-12-24. Nothing here is deployed.

```mermaid
flowchart LR
  subgraph U["① Not reviewed · clean machine, no identity"]
    pr["Pull request"]
    agent["AI coding agent"]
  end
  main["main<br/>reviewed"]
  subgraph B["② Build · makes a file, can't deploy"]
    build["Trusted build"]
    sign["Sign"]
  end
  subgraph DEP["③ Deploy · one identity per app"]
    d3["Tier 3<br/>the gate decides"]
    d2["Tier 2<br/>gate + required template"]
    d1["Tier 1 · ④ private network<br/>a person approves"]
  end
  subgraph PR["⑤ Production asks: who built you?"]
    posters["Poster site"]
    app["Ticket app"]
    gates["Station gates"]
  end

  pr & agent -- "review" --> main --> build --> sign
  sign -- "file + proof" --> d3 & d2 & d1
  d3 --> posters
  d2 --> app
  d1 --> gates
  pr -. "nothing" .-x gates
```

## Trust boundaries

| Line | What crosses it | Control |
|---|---|---|
| 1 Reviewed or not | a merge | review; no secrets, identity or trusted cache before it |
| 2 Build or deploy | a signed file | separate jobs and identities; the deploy checks the signer |
| 3 Which tier | nothing | an identity, environment and service connection per app |
| 4 Which machine | nothing | a clean machine per job; the private ones serve one repo |
| 5 The last door | an image or package | admission policy, or a role only the deploy job has |
