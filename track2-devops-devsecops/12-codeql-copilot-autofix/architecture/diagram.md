# T2·12 · Finding Code Vulnerabilities with GitHub CodeQL and Copilot Autofix: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/12-codeql-copilot-autofix/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: **run live on 2026-12-24** in a test organization, all checks PASS ([evidence](../evidence/)).

```mermaid
flowchart LR
  web["Resident's browser<br/>?name=O'Brien"]
  subgraph APP["ellery-portal"]
    srv["server.js<br/>source"]
    sql["permits.js<br/>text + name"]
    old["archive.js<br/>lookup()"]
    db[("Permits")]
  end
  subgraph GH["GitHub"]
    cq["① CodeQL<br/>js · python · actions"]
    own["② our own query"]
    sar["② ellery-grants<br/>SARIF"]
    al["Alerts"]
    fix["③ Copilot Autofix"]
    tst["④ two tests"]
    gate["⑥ ruleset<br/>High or higher"]
    main["main"]
  end
  per["Reviewer"]

  web --> srv --> sql --> db
  srv --> old --> db
  sql -. "read by" .-> cq --> al
  old -. "read by" .-> own --> al
  db -. "schema.sql" .-> sar --> al
  al --> fix --> tst --> per --> gate --> main
  al -- "⑤ dismiss, with a reason" --> per
  srv == "⑦ Security alerts: None" ==> main
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Browser → server | a name, or something that only looks like one | a query parameter |
| CodeQL → a library it doesn't know | nothing: the trail ends there | our own query names the sink |
| Autofix → your code | a suggested diff | two tests, and a person who reads it |
| Pull request → `main` | new code | the ruleset, at *High or higher* |
