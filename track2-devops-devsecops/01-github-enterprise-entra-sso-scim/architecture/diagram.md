# T2·01 · Setting Up a Secure GitHub Enterprise with Entra ID SSO and SCIM: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/01-github-enterprise-entra-sso-scim/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: the organization steps and the event hub **ran live on 2026-12-24** ([evidence](../evidence/)). **Not run in an enterprise yet.**

```mermaid
flowchart LR
  dev["Developer<br/>joins · moves · leaves"]
  subgraph ENTRA["Microsoft Entra ID"]
    grp["Groups"]
    ca["③ Conditional Access<br/>IP conditions"]
    app["③ GitHub EMU (OIDC) app"]
    scim["③ Provisioning job (SCIM)"]
  end
  subgraph GHE["GitHub enterprise · managed users"]
    pol["④ Member policies<br/>base none · no forks"]
    ai["⑦ Copilot policies<br/>models · agents · MCP"]
    team["⑤ Teams = Entra groups"]
    org["Organizations"]
    repo["Private and internal repos"]
    log["⑥ Audit log + Git events"]
    setup["⑧ Setup user<br/>recovery codes"]
  end
  subgraph AZ["Azure"]
    eh["⑥ Event hub<br/>send-only key"]
    sen["Sentinel (T1·25)"]
  end
  audit["① ⑨ audit-org · leaver-audit"]

  dev -- "sign-in" --> ca --> app -- "OIDC" --> org
  grp --> scim -- "create · update · suspend" --> team --> org --> repo
  pol --> org
  ai --> org
  org --> log -- "stream" --> eh --> sen
  setup -. "Entra is down" .-> org
  audit -. "Entra list vs GitHub list" .-> org
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Developer → GitHub | sign-ins, tokens, SSH keys | OIDC through Entra; IP conditions checked per token use |
| Entra → GitHub | who exists, which groups | SCIM with the setup user's vaulted token |
| Enterprise → organization | rules org owners can't weaken | policies enforced at the enterprise |
| GitHub → Azure | every audit and Git event | event hub key that can send and can't read |
