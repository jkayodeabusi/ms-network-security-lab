# T1·01 · Phishing-Resistant Sign-In with Microsoft Entra Passkeys and Conditional Access

**Solution report** · status: **deployed to a dev tenant 2026-12-16**, Conditional Access in report-only · `verify.ps1`: all automated checks PASS · every exhibit is real output in [`../evidence/`](../evidence/) or a guide screenshot · Steps 5, 6 and 14 are portal-only and were not run

| | |
|---|---|
| **Company** | Harbourline Mutual, a 2,000-person insurer (fictional) |
| **Who asks** | The CISO, after the second incident in a month |
| **The problem** | at 02:07 a claims agent got 40 MFA prompts and approved one; a week later an AI-cloned voice talked the help desk into a password reset |
| **What must stay true** | nothing a person can be talked out of (a push approval, an SMS code, a voice) unlocks an account; the change can be proven before it's enforced |
| **Track and tags** | Track 1 · Block A · Identity · SC-500 / SC-100 |

---

## 1. The business scenario

Harbourline already has MFA. Both incidents went through it. Push approvals can be bombed until someone taps Yes, SMS codes can be read out to a caller, and the help desk can't tell a cloned voice from the real branch manager. The CISO's request:

> Make the sign-in something a person can't be tricked into giving away, and make the help desk check a face, not a voice.

## 2. The CISO's questions, step by step

1. **Who does this touch first?** A **pilot group** of claims staff. Every method, compliance and CA setting targets it, and two **break-glass** accounts are the only exclusion.
2. **What replaces the push prompt?** **Passkeys (FIDO2)**. The browser releases the credential only to the real Microsoft sign-in page, so there's nothing to approve and nothing a fake page can collect.
3. **How does a new or locked-out user get a passkey without a password?** A **Temporary Access Pass**: one-time, at most 8 hours.
4. **What about SMS and voice?** Switched off for the pilot. They were already off tenant-wide in this tenant.
5. **And passwords?** **Password protection** bans company words; **SSPR** uses strong methods only (portal steps).
6. **Is the laptop healthy?** An **Intune compliance** policy checks BitLocker, Secure Boot, code integrity and the minimum OS.
7. **Who decides?** **Conditional Access**: block legacy authentication, require the *Phishing-resistant MFA* authentication strength, a compliant device, and a step-up on risk from **ID Protection**. All five policies run in report-only first.
8. **What if a session cookie is stolen anyway?** A block-outside-the-office policy with **CAE strict location**. Exchange and SharePoint reject the token the moment it's used from outside the office's named location.
9. **What stops the cloned voice?** A **Verified ID Face Check** before any TAP is issued.
10. **Prove it.** Report-only results in the **sign-in logs**, and `verify.ps1` reads every setting back.

## 3. Architecture

See [diagram.md](diagram.md) for the Mermaid version with trust boundaries.

The interactive version ([open it in your browser](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/01-phishing-resistant-sign-in/architecture/solution-report.html)) draws the same architecture with the official Azure icons. Pick the good sign-in, the attacks it stops, the help-desk reset or the proof path. You can also step through each build phase, or play the story from Setup to Resolution, with the real lab result on every service.

**Read it as one rule and three stops.** The rule: no factor a person can hand over unlocks an account. The three stops: a fake page gets no passkey, there's no SMS or voice code to steal, and a replayed token fails outside the office.

## 4. Every service and its job

| Service | Its job at Harbourline | What it stops | The one setting |
|---|---|---|---|
| **Entra ID groups** (taught) | scope every step to the claims pilot | a tenant-wide change on day one | assigned membership; break-glass group excluded everywhere |
| **Passkeys (FIDO2)** (taught) | a credential bound to the real site | push bombing and adversary-in-the-middle phishing | authentication methods policy: passkeys on for the pilot |
| **Temporary Access Pass** (taught) | password-less onboarding and recovery | a reset that hands over a reusable secret | one-time = yes, max 480 min |
| **SMS and voice** (taught, turned off) | removed for the pilot | codes read out to a caller; SIM swap | pilot excluded from both methods |
| **Password protection + SSPR** (taught, portal) | ban company words; reset with strong methods | "Harbourline2026!" and reset by SMS | custom banned list enforced |
| **Intune compliance** (taught) | marks the laptop healthy or not | a stolen password used from an unmanaged device | Windows policy, min OS 10.0.22631 |
| **ID Protection** (AI) | risk scores on every sign-in and user | impossible travel, token anomalies, leaked credentials | risk used as a CA condition (its own risk policies retired 1 Oct 2026) |
| **Conditional Access** (taught) | the decision on every sign-in | anything below the bar, once On | grant = authentication strength *Phishing-resistant MFA* |
| **Named location + CAE strict location** (taught) | reject a token outside the office's IPs, mid-session | a stolen session replayed from another network | session: *Strictly enforce location policies*; created Off |
| **Sign-in logs** (taught) | show what report-only policies would have done | turning a policy on blind | Report-only tab |
| **Verified ID Face Check** (AI, portal) | live face match against the employee credential | a cloned voice talking the help desk into a reset | Verified ID > Add-ons > Face Check |
| **Graph PowerShell + Graph Bicep** (the lab) | build, verify and tear down from code | drift between guide and reality | `-WhatIf` first; `-Enforce` last |

## 5. Build phases

| Phase | What gets built | Deliverable | Exhibits |
|---|---|---|---|
| 1 · Scope | pilot users and group; check the break-glass accounts | everything targets one group | A |
| 2 · Credentials | passkeys, one-time TAP, SMS and voice off | a credential that can't be phished | A, G |
| 3 · Passwords and reset | banned passwords, SSPR (portal) | no company-word passwords | — |
| 4 · Device | Intune compliance | only healthy Windows devices count | A |
| 5 · Decision | five CA policies, report-only | every sign-in judged, nothing enforced yet | A, D, H |
| 6 · Strict location | trusted named location; block-outside policy with CAE strict location, Off | a stolen session is useless outside the office | A, B, C, E |
| 7 · Help desk | Face Check before any TAP (portal) | the help desk checks a face | — |

## 6. Exhibits (real lab output, 2026-12-16)

| | What was tested | Result |
|---|---|---|
| **A** | `verify.ps1` after deploy | every automated check PASS; Steps 5, 6, 14 MANUAL ([verify-after.txt](../evidence/verify-after.txt)) |
| **B** | CAE session control in a report-only policy | Graph error **1085**: "CAE controls cannot be set in report-only mode", so the policy is created Off ([graph-errors.txt](../evidence/graph-errors.txt)) |
| **C** | CAE mode `strictEnforcement` | Graph error **1138**: "not supported and has been rolled back", so the lab uses `strictLocation` |
| **D** | CA policy list in the portal | five Report-only, Strict CAE Off ([guide screenshot](../guide/img/t1-01-step-08-ca-policy-list.png)) |
| **E** | Strict CAE session control in the portal | only *Disable* or *Strictly enforce location policies (Preview)* ([guide screenshot](../guide/img/t1-01-step-13-strict-location-policy.png)) |
| **F** | Graph Bicep group, first run | NotFound on read-back (Entra replication); retry added, second run clean |
| **G** | tenant before the lab | passkeys and TAP already on for All users; SMS and voice already off |
| **H** | switching policies On | blocked: security defaults still on in the dev tenant |
| **I** | a pilot user signs in with a passkey | **not run**: no TAP issued or key registered in this run |

## 7. Decisions and limits
- [ADR-001](adr-001-auth-strength-vs-require-mfa.md): authentication strength *Phishing-resistant MFA* instead of "Require MFA" with number matching.
- [Threat notes](threat-notes.md): a STRIDE pass on the sign-in path.
- Your real egress IPs, tenant and subscription IDs live only in the git-ignored `scripts/config.local.psd1`. The public config holds a documentation range (203.0.113.0/24).
