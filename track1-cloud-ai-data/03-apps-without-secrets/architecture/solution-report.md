# T1·03 · Securing Azure Workload Identities with Managed Identities and Federated Credentials

**Solution report** · status: **run live on 2026-12-25, torn down on 2026-12-27** in a dev tenant and a test subscription.

| | |
|---|---|
| **Company** | Wrenfield Payroll, payroll for other companies (fictional) |
| **Who asks** | The operations lead, after a customer spots their own payroll email in a scam |
| **The problem** | thirty people consented to a fake AI email assistant, and the company's own integrations run on secrets in config files |
| **What must stay true** | no app reads mail unless a person whose job it is approved it; no integration holds something that can be copied |
| **Track and tags** | Track 1 · Block A · Identity · SC-500 / SC-100 |

---

## 1. The business scenario

A customer forwards a scam that quotes a private payroll email. No mailbox shows a strange sign-in. Passwords are reset
and the leak goes on. The clue is an app: "AI Mail Assistant", approved by thirty people, allowed to read mail and stay
signed in. Then the review turns up something of Wrenfield's own: a payroll sync app whose secret has sat in a config file
for months.

## 2. The clues, step by step

1. **Who else can read our mail?** The **grant review** lists every app, its permissions and who said yes. One is HIGH.
2. **How do we get it out?** **Disable** the app, **remove** the consents, **revoke** sessions. A password reset does none of that.
3. **Why could thirty people let it in?** The **user consent setting** allowed any app. Now it's basic sign-in only.
4. **What if someone needs a real app?** The **admin consent workflow** gives them a form and a reviewer.
5. **What about our own apps?** A **managed identity** reads the payslips: one role, one container, no key.
6. **And the app that needs Microsoft Graph?** It trusts that identity through a **federated credential**. The secret is deleted.
7. **Will someone just add a new secret?** An **app management policy** refuses it.
8. **Could the app be used from somewhere else?** **Conditional Access for workload identities** blocks that (optional licence).
9. **Who keeps looking?** **App governance** alerts on over-privileged apps and odd mail reading.

## 3. Architecture

See [diagram.md](diagram.md) for the Mermaid version with trust boundaries. The interactive version is
`solution-report.html`: pick the attack, the clean-up, the no-secret sign-in or the watch path, step through the phases, or
play the story.

**Read it as two questions.** Which apps can sign in here? What proves it's them?

## 4. Every service and its job

| Service | Its job at Wrenfield | What it stops | The one setting |
|---|---|---|---|
| **Grant review script** (the lab) | list every app and who said yes | an app nobody remembers | run it weekly |
| **Revoke script** (the lab) | cut an app off fully | "we reset the password" | disable, delete grants, revoke sessions, in that order |
| **User consent settings** (taught) | decide what a user may agree to | the next Accept click | verified publishers and own apps, low-impact permissions only |
| **Admin consent workflow** (taught) | somewhere to ask | people working round the block | at least two reviewers, 7-day expiry |
| **Managed identity** (taught) | sign in to Azure with nothing to copy | a key in a config file | user-assigned; one role on one container |
| **Storage, shared key off** (reused) | hold the payslips | an account key that opens everything | `allowSharedKeyAccess: false` |
| **Federated credential** (taught) | swap the identity's token for the app's | the client secret | subject = the identity's object ID |
| **App management policy** (taught) | refuse new secrets | the old habit | `passwordAddition`; report mode first |
| **Conditional Access for workload identities** (taught, optional) | tie the app to known addresses | a stolen app credential used elsewhere | Block, everywhere except the named location |
| **App governance** (taught, portal) | watch apps after approval | quiet over-reach | Overprivileged app template, alerts first |

## 5. Build phases

| Phase | What gets built | Deliverable | Exhibits |
|---|---|---|---|
| 1 · Find and cut off | review and revoke scripts | the app is out, with evidence | A, B |
| 2 · Close the door | user consent, classifications, admin consent workflow | nobody can hand over mail alone | C |
| 3 · Take the secret away | managed identity, storage, federated credential, proof | an app with nothing to steal | D, E |
| 4 · Keep it that way | no-new-secrets policy; optional Conditional Access; app governance | the habit can't come back | F |

## 6. Exhibits

| | What was tested | Result |
|---|---|---|
| **A** | the "before" state, then the full build, live | before: 10 FAIL. After: 17 PASS, 0 FAIL, 2 WARN, 2 MANUAL |
| **B** | cut off the AI app, live | switched off, 3 consents removed, 3 users signed out. It refuses an app that isn't the lab's (fake tenant) |
| **C** | break it: `Mail.Read` marked low impact, live | exactly 1 FAIL, on a rule that isn't read from the config. Restored: 0 FAIL |
| **D** | Bicep, both templates, live | deployed; a second full run changed nothing it shouldn't |
| **E** | sign in with no secret, from a container, live | 5 PASS on the first run. Another app using the same token is refused (`AADSTS7000112`) |
| **F** | Entra refuses a new client secret, live | HTTP 400, `CredentialTypeNotAllowedAsPerAppPolicy` |

Saved output: [evidence/live](../evidence/live/).

## 7. Decisions and limits
- [ADR-001](adr-001-identity-instead-of-secret.md): the app trusts a managed identity instead of holding a secret.
- [Threat notes](threat-notes.md): a STRIDE pass on apps that sign in.
- **The AI app is simulated.** It has no code and no credential, and reads nothing. Its consent records are written by an admin.
- **Conditional Access for workload identities isn't built by default.** It needs its own licence, and it doesn't cover other
  companies' apps, so it would not have stopped this one.
- **Not tested:** the consent screen seen by a signed-in user, and Conditional Access for workload identities.
- Real tenant, subscription and object IDs live only in the git-ignored `scripts/config.local.psd1`.
