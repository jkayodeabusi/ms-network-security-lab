# T2·03 · Replacing Personal Access Tokens with GitHub Apps and Workload Identity Federation: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/03-github-apps-workload-identity-federation/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: built and checked offline on 2026-12-24 ([evidence](../evidence/)). **Steps 1 to 7 ran live the same day; Azure DevOps did not.** App federation is a public preview.

```mermaid
flowchart LR
  leak["Leaked classic PAT<br/>line 4,812"]
  subgraph ORG["GitHub organization"]
    pol["② Token policy<br/>classic restricted"]
    subgraph BOT["larkfield-release-bot"]
      wf["⑤ release-notes.yml<br/>main · workflow_dispatch"]
      copy["untrusted-copy.yml"]
    end
    oidc["GitHub OIDC<br/>signed claims"]
    app["④ GitHub App<br/>contents: read"]
    fed["⑤ Federation policy<br/>repo + file + branch + event"]
    ledger["larkfield-ledger"]
    notes["larkfield-vault-notes"]
  end
  subgraph ADO["Azure DevOps → Azure"]
    pipe["Pipeline"]
    conn["⑧ Service connection<br/>federated, no secret"]
    entra["Entra ID"]
  end

  wf --> oidc --> fed --> app -- "1-hour token, 1 repo" --> ledger
  copy -. "401" .-> fed
  app -. "not installed" .-> notes
  leak -. "403" .-> pol
  pipe --> conn --> entra
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Workflow → app | an OIDC token's claims | the federation policy: every condition must match |
| App → repositories | a one-hour installation token | installed on one repo; contents read only |
| Person → organization | a personal token | classic refused; fine-grained approved by an owner |
| Pipeline → Azure | a signed token from the service connection | federated credential in Entra; role on the target only |
