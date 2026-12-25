# T2·19 · AI-assisted incident response: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/19-incident-response-sre-agent/architecture/solution-report.html). Pick a path, or play the story.

> Status: run live on 2026-12-25 (UTC), 12 PASS, with a stand-in for the AI. Torn down after; the traces are kept.

```mermaid
flowchart LR
  visitor["visitors"] --> shop["① shop<br/>one show page"]
  shop -- "③ 2 calls, then 25" --> seats["① seats<br/>holds, in memory"]
  mailer["① mailer<br/>loud, and innocent"]
  shop --> ai["② Application Insights<br/>one trace per page"]
  seats --> ai
  mailer --> ai
  ai -- "p95 over 500 ms" --> alert["② alert"]
  alert --> resp["⑤ responder<br/>(here: a stand-in)"]
  resp -- "asks" --> ai
  resp -- "numbers + a proposal" --> issue["⑤ incident issue"]
  issue --> person["a person<br/>④ five questions in KQL"]
  person -- "no restart" --> pr["⑦ pull request<br/>Fixes #N"]
  pr --> deploy["⑦ deploy<br/>OIDC, production"] --> shop
  resp == "⑥ autonomous: restart" ==> seats
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Services → Application Insights | traces, and what's written in errors | no customer data in logs |
| Alert → responder | "it's slow" | an alert says **that**, never **why** |
| Responder → Azure | reading, restarting | Monitoring Reader; Website Contributor on three apps; **review mode** |
| Responder → people | numbers and a proposal | an issue, with the queries next to it |
| The fix → production | a new version | pull request, a test that counts calls, OIDC |
