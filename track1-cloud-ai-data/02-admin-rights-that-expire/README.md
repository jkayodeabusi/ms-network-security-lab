# T1·02 · Just-in-Time Admin Access with Microsoft Entra Privileged Identity Management

**Microsoft Entra PIM, administrative units, custom roles, protected actions and a resource lock, built as one
solution.** Track 1 · Block A · Identity and access. The video: *Just-in-Time Admin Access with Microsoft Entra Privileged Identity Management* on SecureTechWithJKA.

**New here? Start with the story:** [play it in your browser](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/02-admin-rights-that-expire/in-plain-english.html) or [read it in plain English](in-plain-english.md)

**Interactive solution report:** [open it in your browser](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/02-admin-rights-that-expire/architecture/solution-report.html) (architecture diagram, build phases and the live results)

- [Architecture diagram (Mermaid) and trust boundaries](architecture/diagram.md)
- [Solution report](architecture/solution-report.md)
- [ADR-001](architecture/adr-001-eligible-vs-standing-admin.md)
- [Threat notes](architecture/threat-notes.md)
- [Evidence: real output](evidence/live/)
- [Click-through guide with screenshots](guide/click-through.md)

**Run live on 2026-12-25** in a dev tenant: 32 PASS · 0 FAIL · 4 WARN · 3 MANUAL, broken on purpose (2 FAIL), restored,
then torn down and read back. Not run: activating a role as a test user, the enforced protected-action prompt (the policies
stayed in report-only), the break-glass alert test, and the optimization agent.

> **COST / LICENCE**
> - Run in a **dev or trial tenant** and a **test subscription**. PIM settings for Global Administrator apply to the
>   whole tenant.
> - **Entra ID P2 or Entra ID Governance:** PIM (Steps 2, 3). **Entra ID Governance:** access reviews (Step 7).
> - **Entra ID P1:** administrative units, custom Entra roles, protected actions (Steps 5, 8).
> - **Defender CSPM:** the over-privilege review (Step 6), billed per resource after its trial.
> - **Security Copilot capacity:** the CA optimization agent (Step 11). Microsoft 365 E5 includes 400 SCUs a month
>   per 1,000 licences.
> - **Azure:** the App Service plan is **F1 (free)**. Log Analytics bills per GB (1 GB daily cap set); the alert rule
>   costs a few cents a month. Run `teardown.ps1` when you're done.

## The problem

Kestrel Pay, a fictional fintech: fourteen permanent Global Administrators, and a contractor who still holds Owner on
production months after the work ended. The fix is not fewer admins. It's **rights that are borrowed, for an hour,
with a witness.**

## What hands off to what

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Break-glass accounts + alert | A way back in, watched | The confidence to remove everything else |
| 2 | PIM for Entra roles | Global Admin becomes eligible: 2 h, approval, auth context | A list of who is *eligible* (Step 7) |
| 3 | PIM for Azure roles | Owner on production becomes eligible, approval, ends with the contract | An approval gate in front of delete |
| 4 | Azure custom role | The contractor gets restart + swap, not Owner | Less to borrow |
| 5 | Administrative units | Help desk scoped to Dublin; executives in a restricted AU | Smaller blast radius |
| 6 | Defender CSPM (CIEM) | Finds identities with far more than they use | Right-sizing work |
| 7 | Access reviews | Someone who knows asks: still needed? | Removals |
| 8 | Protected actions | Changing CA needs a fresh phishing-resistant sign-in | CA can't be quietly switched off |
| 9 | Resource lock | Delete fails, even for Owner | A speed bump (Owner can remove it) |
| 10 | Graph PowerShell bulk | Standing → eligible from a CSV, with evidence | A repeatable control |
| 11 | CA optimization agent | Finds users and apps no policy covers; proposes in report-only | A human decision |

## Two ways to build it

- **Code:** `scripts/deploy.ps1` (Graph PowerShell + ARM REST) and `bicep/` (Graph Bicep + Azure Bicep).
- **Portal:** `guide/click-through.md`, same 11 steps.

Then `scripts/verify.ps1` reads everything back and prints PASS / FAIL / WARN / MANUAL per step.

## Run it

```powershell
# 1. Create scripts/config.local.psd1 (git-ignored): TenantId, UpnSuffix, OperatorUpn, SubscriptionId, BreakGlassUpns (existing accounts)
# 2. Sign in to both planes
az login --tenant <your dev tenant id>
# 3. Preview, deploy, verify
.\scripts\deploy.ps1 -WhatIf
.\scripts\deploy.ps1
.\scripts\verify.ps1       # first run opens a consent window (read-only scopes): approve it within 2 minutes
# 4. Break it (break-it.md), then put it back
# 5. Clean up
.\scripts\teardown.ps1
```

## What the live run taught us

- **MFA and an authentication context can't both be on** in a PIM role (`MfaAndAcrsConflict`). The order of changes matters.
- **The delete lock blocks more than deletes:** removing a role eligibility under it fails too (`ResourceIsLocked`).
- **A published authentication context can't be deleted.** Unpublish it first.
- **Entra protects privileged users for a few minutes** after their roles or restricted unit are gone. Teardown retries.
- **F1 App Service quota can be 0** in a region. Change `Location` in `config.psd1` (we used `swedencentral`).

## Permissions

- **Graph scopes** (asked for at sign-in, listed in `scripts/common.ps1`): RoleManagement.ReadWrite.Directory,
  RoleManagementPolicy.ReadWrite.Directory, RoleEligibilitySchedule.ReadWrite.Directory,
  RoleAssignmentSchedule.ReadWrite.Directory, AdministrativeUnit.ReadWrite.All, Policy.ReadWrite.ConditionalAccess,
  Policy.Read.All, Application.Read.All, User.ReadWrite.All, Group.Read.All, UserAuthenticationMethod.Read.All.
  `verify.ps1` uses read-only scopes.
- **Roles:** Global Administrator of the dev tenant; Owner of the test subscription.

## Portal-only steps (said honestly)

No supported API was documented on 2026-12-14 for these, so they're guide steps and `verify.ps1` marks them MANUAL
or reads them back: sending sign-in logs to Log Analytics (1b; read-back works through Azure Resource Manager), the over-privilege review (6), access reviews of roles
(7), binding protected actions (8; read-back only), and the CA optimization agent (11).
