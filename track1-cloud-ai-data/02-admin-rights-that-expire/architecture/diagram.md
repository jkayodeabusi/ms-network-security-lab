# T1·02 · Just-in-Time Admin Access with Microsoft Entra Privileged Identity Management: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/02-admin-rights-that-expire/architecture/solution-report.html). It uses the official Azure icons, and lets you pick a path or a phase, or play the story.

> Status: dry run (`deploy.ps1 -WhatIf`) in a dev tenant on 2026-12-16. The lab has **not been deployed yet**.

```mermaid
flowchart LR
  admin["Platform admin"]
  contractor["Contractor<br/>contract ends 2027-03-31"]
  helpdesk["Help desk"]
  attacker["Attacker<br/>stolen admin session"]
  subgraph TENANT["Kestrel Pay tenant · Microsoft Entra ID"]
    bg["① Break-glass bg-01 / bg-02<br/>excluded from CA · watched"]
    pim["② PIM for Entra roles<br/>eligible · 2 h · approval · c1"]
    appr["T1-02 PIM approvers"]
    roles["Global Admin<br/>Privileged Role Admin"]
    ctx["Auth context CA<br/>c1 + c2 → phishing-resistant"]
    prot["⑧ Protected actions<br/>CA changes need c2"]
    au["⑤ Administrative units<br/>Dublin · Executives (restricted)"]
    rev["⑦ Access reviews"]
    agent["⑪ CA optimization agent"]
    bulk["⑩ Bulk cleanup<br/>convert-to-eligible.ps1"]
  end
  subgraph SUB["Test subscription (stands in for production)"]
    subgraph RG["rg-t102-prod"]
      app["Payment API<br/>App Service F1"]
      custom["④ App Operator<br/>custom role"]
      pimaz["③ PIM for Azure Owner<br/>eligible until 2027-03-31"]
      lock["⑨ Delete lock"]
    end
    def["⑥ Defender CSPM (CIEM)"]
    law["Log Analytics"]
    alert["Break-glass alert"]
  end

  admin -- "request activation" --> pim
  pim -- "approve?" --> appr
  pim -- "fresh sign-in (c1)" --> ctx
  pim -- "active ≤ 2 h" --> roles
  contractor -- "daily work" --> custom -- "restart · swap" --> app
  contractor -- "Owner: eligible only" --> pimaz
  helpdesk -- "Dublin users only" --> au
  bg -- "sign-in logs" --> law -- "query every 5 min" --> alert
  rev -- "still needed?" --> roles
  def -- "right-size" --> pimaz
  agent -- "gaps (report-only)" --> ctx
  bulk -. "standing → eligible" .-> roles
  attacker -. "✗ no standing GA" .-> pim
  attacker -. "✗ CA change needs c2" .-> prot
  attacker -. "✗ delete fails" .-> lock
```

## Trust boundaries
1. **Person → admin role.** Nobody holds Global Admin or Privileged Role Admin permanently except the two break-glass accounts. Activation needs a reason, an approver and a fresh phishing-resistant sign-in (authentication context c1), and ends after 2 hours.
2. **Contractor → production.** Day-to-day work uses the **App Operator** custom role (restart and slot swap only). Owner on `rg-t102-prod` is an eligible PIM assignment that expires on the contract end date.
3. **Help desk → users.** Helpdesk Administrator is scoped to the **Dublin** administrative unit. Executives sit in a **restricted management** AU that tenant-level admins can't change either.
4. **Admin → Conditional Access.** Creating, changing or deleting a CA policy is a **protected action** bound to authentication context c2.
5. **Anyone → production delete.** A **CanNotDelete** lock. It's a speed bump: an Owner can remove it, which is why Owner itself is behind PIM.

## Data plane vs control plane
- **Data plane:** the payment API (App Service, F1) is the only workload, and it stands in for Kestrel Pay's real one.
- **Control plane:** almost everything in this lab is control plane: role assignments, PIM policies, CA, AUs and locks. `deploy.ps1` writes them through Microsoft Graph and the Azure Resource Manager API; Bicep deploys the approvers group, App Service, workspace, alert, custom role and lock.

## Optional parts
- **Diagnostic settings** for Entra sign-in logs → Log Analytics are a portal step (guide Step 1b). The break-glass alert needs them.
- **Access reviews** need Microsoft Entra ID Governance. **Defender CSPM** is billed after its trial. The **CA optimization agent** needs Security Copilot SCUs.
- **Slot swap** needs App Service S1 or higher, so the lab's F1 plan shows the role, not a swap.
