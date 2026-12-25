# T2·14 · Rolling Out GitHub Advanced Security Across 1,400 Repositories: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/14-rolling-out-github-advanced-security/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: **run live on 2026-12-24** in a test organization with six repos, 14 PASS ([evidence](../evidence/)). The 1,400 are made-up sample data.

```mermaid
flowchart LR
  subgraph ORG["The organization"]
    sec["② security team<br/>security manager role"]
    c1["② 1-prevent<br/>enforced, every repo"]
    c2["③ 2-scan<br/>wave by wave"]
    camp["④ campaign<br/>one class, one date"]
  end
  subgraph FLEET["Repos"]
    waves["① waves<br/>pilot 20, then 200 at a time"]
    repo["a repo"]
    own["a repo with its own scan"]
  end
  codeql["③ CodeQL"]
  alerts["alerts"]
  fix["⑤ Copilot Autofix<br/>writes a draft"]
  test["⑤ one shared test"]
  human["⑤ a person reads it"]
  gate["⑥ ruleset<br/>new alerts only"]
  main["main"]
  bot["⑦ a helper bot"]

  sec --> c1 --> repo
  c2 --> waves --> repo --> codeql --> alerts
  own -- "keeps its scan" --> codeql
  alerts --> camp --> fix --> test --> human --> gate --> main
  bot -- "refused" --> alerts
  bot == "dismissal line off: closed" ==> alerts
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Repo admin → the organization's switches | "turn that off for us" | an enforced configuration |
| A bot's token → the alerts | a bulk dismissal | Prevent direct alert dismissals |
| Copilot Autofix → `main` | code nobody typed | a test, CodeQL, and a person |
| A pull request → `main` | a new hole | the ruleset |
