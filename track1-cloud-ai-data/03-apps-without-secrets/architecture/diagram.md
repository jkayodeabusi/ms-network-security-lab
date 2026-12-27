# T1·03 · Securing Azure Workload Identities with Managed Identities and Federated Credentials: architecture

**Interactive version:** `architecture/solution-report.html` in this folder. It uses the official Azure icons, and lets you
pick a path or a phase, or play the story.

> Status: run live on 2026-12-25, torn down on 2026-12-27.

```mermaid
flowchart LR
  staff["Payroll staff"]
  attacker["Attacker<br/>behind an AI app"]
  subgraph TENANT["Wrenfield tenant · Microsoft Entra ID"]
    aiapp["AI Mail Assistant<br/>(simulated)"]
    grant["Consent<br/>Mail.Read · offline_access"]
    review["① Grant review<br/>② Revoke"]
    consent["③ User consent settings<br/>low impact only"]
    acw["④ Admin consent workflow"]
    app["⑥ Payroll Sync app<br/>no secret"]
    fic["⑥ Federated credential"]
    policy["⑦ No new secrets policy"]
    ca["⑧ Conditional Access<br/>for the app (optional)"]
  end
  subgraph SUB["Test subscription · rg-t103-wrenfield"]
    job["Payroll sync job<br/>(proof container)"]
    mi["⑤ Managed identity"]
    st["Storage: payslips<br/>keys off"]
  end
  gov["⑨ App governance<br/>Defender for Cloud Apps"]
  graph["Microsoft Graph"]

  attacker --> aiapp --> consent
  staff -- "clicks Accept" --> consent
  consent -. "✗ mail needs an admin" .-> grant
  consent -- "ask instead" --> acw
  review -- "finds and removes" --> grant
  job --> mi -- "read one container" --> st
  mi -- "token" --> fic --> app -- "User.Read.All" --> graph
  policy -- "refuses new secrets" --> app
  ca -. "known addresses only" .-> app
  gov -- "watches" --> graph
```

## Trust boundaries
1. **Person → app.** A user can say yes to basic sign-in only. Anything that reads mail, files or chats goes to a reviewer.
2. **Outside app → tenant data.** The consent record is the key. Remove it and the app is out, once its last access token
   expires.
3. **Azure → managed identity.** Only a resource that has the identity attached can use it. Nobody can copy its credential.
4. **Managed identity → app.** The federated credential names one issuer, one subject and one audience. All three must match.
5. **Payroll sync → storage.** One role, on one container. Account keys are switched off, so there's no way round it.

## Data plane vs control plane
- **Data plane:** the payslips container and Microsoft Graph. The proof container touches both, and prints results only.
- **Control plane:** consent settings, the admin workflow, app registrations, federated credentials and policies. The scripts
  write them through Microsoft Graph; Bicep builds the identity, storage, apps and trust.

## Optional parts
- **Conditional Access for the app** needs Workload ID Premium. It's off by default, and report-only when you turn it on.
- **App governance** needs Defender for Cloud Apps and is set up in the portal.
