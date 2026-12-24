# T2·09 · Securing Packages and Build Provenance with Azure Artifacts and GitHub Attestations: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/09-packages-build-provenance/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: built and checked offline on 2026-12-24 ([evidence](../evidence/)). **Not run live yet.**

```mermaid
flowchart LR
  npm["npmjs"]
  person["② A person<br/>five questions first"]
  subgraph ADO["Azure Artifacts · orrin-packages"]
    feed["① Feed<br/>one upstream"]
    view["② @Release view<br/>the approved list"]
  end
  subgraph T["orrin-build-tools"]
    build["④ build<br/>can't sign"]
    att["④ attest<br/>runs no packages"]
  end
  subgraph P["orrin-pump-console"]
    rel["④ Immutable release<br/>file + proof"]
    side["⑦ side-door.yml"]
    ai["⑧ The AI's suggestion"]
  end
  ver["⑤ verify-build<br/>signer workflow?"]
  dep["Deploy"]

  npm --> feed
  person -- "promotes one version" --> view
  feed --- view
  view -- "③ Feed Reader" --> build --> att --> rel --> ver --> dep
  side -. "real signature, wrong build" .-x ver
  ai -. "404" .-x view
  ai == "⑨ one line in .npmrc" ==> npm
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Internet → Orrin | a public package | a person promotes one exact version |
| Feed → build | approved packages | Feed Reader, `@Release`, `npm ci`, no install scripts |
| Build → signature | a finished file | separate job that runs no third-party code |
| Release → deploy | a file and its proof | signer workflow, `main`, GitHub-hosted runner |
