# T1·01 · Phishing-Resistant Sign-In with Microsoft Entra Passkeys and Conditional Access: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/01-phishing-resistant-sign-in/architecture/solution-report.html). It uses the official Azure icons, and lets you pick a path or a phase, or play the story.

```mermaid
flowchart LR
  agent["Claims agent<br/>(pilot user)"]
  attacker["Attacker<br/>fake page · push bombing · stolen session"]
  caller["Cloned-voice caller"]
  subgraph TENANT["Harbourline Mutual tenant · Microsoft Entra ID"]
    subgraph SCOPE["Scope"]
      pilot["① T1-01 Claims pilot group"]
      bg["T1-01 Break-glass group<br/>excluded from every CA policy"]
    end
    subgraph CRED["Credentials"]
      pk["② Passkeys (FIDO2)"]
      tap["③ Temporary Access Pass<br/>one-time, ≤ 8 h"]
      sms["④ SMS and voice off"]
      pwd["⑤ Password protection + SSPR<br/>(portal)"]
    end
    subgraph DEV["Device and risk"]
      win["Windows device"]
      intune["⑥ Intune compliance"]
      idp["ID Protection<br/>sign-in and user risk"]
    end
    subgraph DEC["Decision"]
      ca["⑦ Conditional Access<br/>5 policies, report-only"]
      loc["Office named location<br/>(trusted IPs)"]
      strict["⑧ Strict location (CAE)<br/>block outside the office · Off"]
      logs["Sign-in logs<br/>Report-only tab"]
    end
    vid["⑨ Verified ID Face Check<br/>(portal)"]
  end
  apps["Office 365 and all resources"]

  agent --> pilot --> pk -- "phishing-resistant" --> ca
  win --> intune -- "compliant" --> ca
  idp -- "risk level" --> ca
  ca -- "token" --> apps
  ca -- "what it would do" --> logs
  loc -- "excluded" --> strict
  strict -- "CAE: reject mid-session" --> apps
  attacker -. "✗ fake page: no passkey released" .-> ca
  attacker -. "✗ no SMS or voice to steal" .-> sms
  attacker -. "✗ replayed token from outside" .-> strict
  caller -- "face match first" --> vid -- "then a TAP" --> tap -- "register" --> pk
```

## Trust boundaries
1. **Browser → sign-in page.** A passkey is bound to `login.microsoftonline.com`. A look-alike page asks for it, and the browser refuses. That boundary is cryptographic, not a person's judgement.
2. **Sign-in → token.** Conditional Access decides. The grant is the **Phishing-resistant MFA authentication strength**, plus a compliant Windows device and a risk check. Every policy starts in **report-only**.
3. **Token → Exchange and SharePoint.** With continuous access evaluation in strict location mode, the resource itself rejects a token used from an IP outside the office named location, even in the middle of a session.
4. **Help desk → credential.** No reset or TAP without a Verified ID Face Check first. A voice proves nothing any more.
5. **Emergency access.** Two break-glass accounts are the only exclusion, in every policy.

## Data plane vs control plane
- **Data plane:** the agent's sign-ins, token issuance and the CAE checks at Exchange and SharePoint. All of it is in Microsoft's cloud; the lab adds no servers.
- **Control plane:** `deploy.ps1` (Graph PowerShell) and Graph Bicep write policies to Microsoft Graph from your workstation. `verify.ps1` reads them back. The empty resource group `rg-t101-graph-bicep` exists only as the deployment target.

## Optional parts
- **Strict location enforcement** is built and left **Off**. Graph refuses CAE controls in report-only (error 1085). Turn it on with `deploy.ps1 -Enforce`, only once the office's egress IPs are known and stable.
- **Face Check** (Step 9 in the diagram, guide Step 14) is billed per check and stays a portal step.
- **Security defaults** were still on in the dev tenant, so policies can be report-only but not On. Disable security defaults before `-Enforce`.
