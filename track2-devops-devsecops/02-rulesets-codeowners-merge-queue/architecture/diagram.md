# T2·02 · Protecting GitHub Branches with Rulesets, CODEOWNERS and Merge Queue: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/02-rulesets-codeowners-merge-queue/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: run live in a test org on 2026-12-24, all checks PASS ([evidence](../evidence/)). Steps 6 and 10 are optional and not run.

```mermaid
flowchart LR
  lena["Lena<br/>small branch"]
  marcus["Marcus<br/>old clone, --force"]
  agent["Copilot cloud agent<br/>copilot/ branch only"]
  hook["① pre-push hook<br/>skippable"]
  subgraph GH["GitHub · tillbridge-payments"]
    rs["② Ruleset on main<br/>no force · no delete · PR only"]
    pr["Pull request"]
    own["③ CODEOWNERS<br/>payments team"]
    chk["④ Check: test<br/>from GitHub Actions"]
    q["⑤ Merge queue<br/>merge_group"]
    main["main"]
    tag["Tag ruleset v*"]
    ins["Rule suites (audit)<br/>pass · fail · bypass"]
  end
  audit["⑨ bypass-audit.ps1"]

  lena --> hook --> pr
  agent --> pr
  rs --- pr
  pr --> own --> chk --> q --> main --> tag
  marcus -. "--no-verify --force" .-> rs
  rs -. "refused" .-> marcus
  rs --> ins --> audit
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Laptop → GitHub | any push, from any state of any clone | ruleset on the server; the hook only warns |
| Contributor → reviewer | a proposed change | code owner approval, cancelled by new commits |
| Workflow → merge decision | a check result | name **and** source app are required |
| Agent → main | generated code | same rules, plus: the requester can't approve |
| Admin → the rules | ruleset edits, bypasses | JSON in Git, rule insights, audit log |
