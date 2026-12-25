# T2·20 · Designing a Code-to-Cloud Reference Architecture for Agentic DevOps on Microsoft: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/20-capstone-code-to-cloud/architecture/solution-report.html). Pick a path or a bad day, or play the story.

> Status: a design, checked 2026-12-25 (UTC). Nothing here is deployed.

```mermaid
flowchart LR
  P["1 · PLAN<br/>issue + work item"] -->|"what and why"| C["2 · CODE<br/>branch, scan, review"]
  C -->|"a reviewed commit"| B["3 · BUILD<br/>one shared workflow"]
  B -->|"an image with a signed origin"| R["4 · RELEASE<br/>its own identity"]
  R -->|"a deployment record"| N["5 · RUN<br/>Azure"]
  N -->|"traces and findings, with the commit"| S["6 · RESPOND<br/>numbers and a proposal"]
  S -->|"an incident"| P
  a1(["triage agent"]) -.->|"asks"| P
  a2(["coding agent"]) -.->|"its own branch"| C
  a3(["incident agent"]) -.->|"reads, proposes"| S
  h1{{"a person"}} ==>|"yes"| C
  h2{{"a person"}} ==>|"yes"| R
  h3{{"a person"}} ==>|"yes"| S
```

## The board on one page

| Stage | Identity | An agent may | A person says yes to | Hands on |
|---|---|---|---|---|
| 1 Plan | people, SSO | label, comment | refused wishes | issue, work item |
| 2 Code | people; the agent on its own branch | push its branch, open a pull request | every merge | reviewed commit |
| 3 Build | the shared workflow | nothing | – | signed image |
| 4 Release | release identity, production only | nothing | what can't be undone | deployment record |
| 5 Run | the app's own identity | nothing | – | traces, findings |
| 6 Respond | responder | read, propose | every change | incident |
