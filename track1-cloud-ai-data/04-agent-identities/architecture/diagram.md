# T1·04 · Securing AI Agent Identities with Microsoft Entra Agent ID: architecture

**Interactive version:** `architecture/solution-report.html` in this folder. It uses the official Azure icons, and lets you
pick a path or a phase, or play the story.

> Status: run live on 2026-12-25, then torn down.

```mermaid
flowchart LR
  applicant["Applicant<br/>hides a line in a form"]
  subgraph TENANT["Cresswick tenant · Microsoft Entra ID"]
    old["① ② Old agent<br/>plain app, no owner<br/>Sites.ReadWrite.All"]
    sponsors["③ Agent sponsors<br/>Microsoft 365 group"]
    bp["④ Blueprint<br/>holds the sign-in"]
    agent["④ Agent identity<br/>the badge"]
    acct["⑤ Agent's user account<br/>no password"]
    key["⑤ Sites.Selected"]
    inactive["⑦ Inactivity policy<br/>60 · 90 · 455 days"]
    ca["⑧ Conditional Access<br/>for agents (optional)"]
  end
  subgraph SUB["Test subscription · rg-t104-cresswick"]
    run["⑥ Loan intake agent<br/>(simulated, in a container)"]
    mi["Managed identity"]
  end
  subgraph SPO["SharePoint"]
    loans["Loan applications"]
    board["Board papers"]
  end
  reg["⑨ Registry and settings<br/>Microsoft 365 admin center"]
  blast["⑨ Blast radius<br/>Microsoft Defender"]

  applicant --> loans
  old -. "before: every site" .-> board
  sponsors -- "answer for" --> agent
  run --> mi -- "token, no secret" --> bp -- "acts as one agent" --> agent -- "acts as" --> acct --> key
  key -- "read" --> loans
  key -. "✗ refused" .-> board
  inactive -- "switches off when unused" --> agent
  ca -. "only approved agents" .-> agent
  reg -- "lists" --> agent
  blast -- "how far can it reach?" --> agent
```

## Trust boundaries
1. **Applicant → agent.** Everything in an application is untrusted text. We assume the model can be tricked by it.
2. **Azure → blueprint.** The blueprint trusts one managed identity. There's no secret to copy.
3. **Blueprint → agent identity.** The blueprint can act as any of its agents. Unrelated agents get their own blueprint.
4. **Agent's account → SharePoint.** Two locks: the account's group, and one permission on one site, read only. This is the line that
   stops the trick. SharePoint refuses the agent identity without its account (HTTP 401 on our run).
5. **Person → agent.** Sponsors can stop it. Owners and admins can start it again.

## Data plane vs control plane
- **Data plane:** the two SharePoint sites. The agent run touches both and prints counts and results, never file contents.
- **Control plane:** groups (Graph Bicep), blueprint, agent identity and permissions (Microsoft Graph), policies.

## Optional parts
- **Conditional Access for agents** needs an extra licence. Off by default, report-only when you turn it on.
- **Access packages and custom lifecycle policies** are in the same licence group. The guide explains them; the lab doesn't build them.
