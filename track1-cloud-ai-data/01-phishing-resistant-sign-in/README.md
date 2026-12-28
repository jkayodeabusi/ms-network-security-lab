# T1·01 · Phishing-Resistant Sign-In with Microsoft Entra Passkeys and Conditional Access

**Track 1, Microsoft · Cloud, AI and Data Security · Block A · Identity and access**
Episode: *(YouTube link goes here)* · Code tag: `t1-01-v1`

**New here? Start with the story:** [play it in your browser](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/01-phishing-resistant-sign-in/in-plain-english.html) or [read it in plain English](in-plain-english.md) (the problem, the five layers, and what was really tested)

**Interactive solution report:** [open it in your browser](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/01-phishing-resistant-sign-in/architecture/solution-report.html) (architecture diagram, build phases and the real test results)

- [Architecture diagram (Mermaid) and trust boundaries](architecture/diagram.md)
- [Solution report](architecture/solution-report.md)
- [ADR-001](architecture/adr-001-auth-strength-vs-require-mfa.md)
- [Threat notes](architecture/threat-notes.md)
- [Evidence: real output](evidence/)

> **COST / LICENCE**
> - Run in a **dev or trial tenant**.
> - **Entra ID P2** is needed for the risk policies (Steps 11–12); P1 covers the rest of CA.
> - **Intune** is needed for Step 7.
> - **Face Check** (Step 14) needs Entra Suite or the Face Check add-on, which is billed per check.
> - The Azure resource group is only used to run the Graph Bicep deployment and stays empty, so it costs nothing.
> - Teardown: `scripts/teardown.ps1`. Run 2026-12-16 after the screenshots and evidence were captured: nothing left in
>   the tenant or the subscription ([evidence/teardown-2026-12-16.txt](evidence/teardown-2026-12-16.txt)).

## The problem

Harbourline Mutual is a fictional 2,000-person insurer.
- At 02:07, a claims agent receives 40 MFA prompts and taps Approve to make them stop.
- A week later, an AI-cloned voice of a branch manager talks the help desk into a password reset.

**Problem statement:** make the sign-in itself impossible to phish, and make a reset worthless to anyone who isn't who
they claim to be.

## The solution, in hand-off order

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Entra groups | Scope everything to a pilot; exclude only break-glass | the targets for every step below |
| 2 | Passkeys (FIDO2) | A credential bound to the real site, so nothing to approve and nothing to phish | the phishing-resistant strength in Step 9 |
| 3 | Temporary Access Pass | One-time onboarding without ever knowing a password | the passkey registration in Step 2 |
| 4 | SMS and voice off | Remove the methods a fake help-desk call goes after | the strong-methods-only SSPR in Step 6 |
| 5 | Password Protection | Block "Harbourline2026!"-style passwords | — |
| 6 | SSPR | Self-service reset with strong methods only | — |
| 7 | Intune compliance | Proves the device is healthy | the `compliantDevice` grant in Step 10 |
| 8–13 | Conditional Access | Decides every sign-in: block legacy auth, require phishing-resistant MFA, compliant device, risk, CAE | an allow or block on every token |
| 14 | Verified ID Face Check | The help desk verifies a face, not a voice | trust for the TAP issued in Step 3 |

## Two ways to build it (same end state)

- **Code:** `scripts/deploy.ps1`, Graph Bicep in `bicep/`, values in `scripts/config.psd1`.
- **Click-through:** `guide/click-through.md`, with each step tagged with its code.

Prove it either way with `scripts/verify.ps1`.

## Run the code

```powershell
# once
Install-Module Microsoft.Graph.Authentication -Scope CurrentUser
winget install Microsoft.AzureCLI ; az bicep install ; az login

# create scripts/config.local.psd1 (git-ignored) with TenantId, UpnSuffix, OperatorUpn, SubscriptionId, BreakGlassUpns; see the root README
cd scripts
.\deploy.ps1 -WhatIf      # preview every change
.\deploy.ps1 -IssueTap    # deploy (CA in report-only) and issue one-time TAPs to the pilot users
.\verify.ps1              # PASS / FAIL / MANUAL per step
.\deploy.ps1 -Enforce     # only after reading report-only results and registering YOUR passkey
.\teardown.ps1 -WhatIf ; .\teardown.ps1
```

**Permissions:**
- **Graph scopes:** they're listed in `scripts/common.ps1` (`Connect-LabGraph`), and the script requests only those.
- **Bicep deployment:** it uses your `az login` identity, which needs rights to create groups (Groups Administrator or
  higher in the dev tenant).

## What's code and what's portal only

The custom banned password list (Step 5), SSPR (Step 6) and Face Check (Step 14) have no documented Graph path for this
lab, so they are guide-only. `verify.ps1` marks them MANUAL. Sources for every claim are in the episode's `facts.md`.

## Break it

See `break-it.md`: a one-line config change that recreates the hole from the episode.

## Files

```
bicep/       bicepconfig.json (Graph Bicep v1.0.0), main.bicep (groups), main.bicepparam (example)
scripts/     config.psd1, common.ps1, deploy.ps1, verify.ps1, teardown.ps1, requirements.psd1
guide/       click-through.md
break-it.md
state/       created at run time (snapshots, outputs); git-ignored
```
