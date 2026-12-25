# T1·02 · Just-in-Time Admin Access with Microsoft Entra Privileged Identity Management

**Solution report** · status: **run live in a dev tenant on 2026-12-25** (32 PASS · 0 FAIL), broken, restored and torn down · the exhibits are real output in [`../evidence/`](../evidence/); two are marked *not run*

| | |
|---|---|
| **Company** | Kestrel Pay, a fintech (fictional) |
| **Who asks** | The auditor, during the yearly access review |
| **The problem** | fourteen permanent Global Administrators, and a contractor who still holds Owner on production months after the work ended |
| **What must stay true** | admin rights exist only while they're used, with a witness; a stolen admin session finds nothing standing to use; Kestrel Pay never locks itself out |
| **Track and tags** | Track 1 · Block A · Identity · SC-500 / SC-100 |

---

## 1. The business scenario

Kestrel Pay grew fast. Every engineer who once needed Global Admin still has it, and a contractor hired to fix the payment API still holds Owner on the production resource group. The auditor's finding:

> Standing privilege is the biggest risk in this tenant. Every admin right must expire on its own, and every use must be visible.

## 2. The auditor's questions, step by step

1. **Can you take admin away without locking yourselves out?** Two cloud-only **break-glass** accounts, excluded from CA, with an **alert** on every sign-in. Only then does anything else change.
2. **How does an admin get Global Admin now?** **PIM for Entra roles**: eligible, not active. Activation needs a reason, an approver and a fresh phishing-resistant sign-in (authentication context **c1**). It lasts at most 2 hours, and eligibility itself expires after 180 days.
3. **And the contractor's Owner?** **PIM for Azure roles**: Owner on `rg-t102-prod` is eligible only, with approval, and the eligibility ends on 2027-03-31.
4. **What does the contractor use day to day?** A **custom role**, App Operator: restart and slot swap, nothing else.
5. **Can the help desk reset the CEO?** No. Helpdesk Administrator is scoped to the **Dublin administrative unit**; executives sit in a **restricted management AU**.
6. **Who has more than they use?** **Defender CSPM** (CIEM) lists over-privileged identities.
7. **Who checks it stays small?** **Access reviews** every quarter for the privileged roles and guests.
8. **Could a stolen session switch CA off?** Not without context **c2**: CA changes are **protected actions**.
9. **Could one bad command delete production?** A **delete lock** on the resource group.
10. **How do you clean up the fourteen?** **Bulk conversion** from a CSV, with an evidence file, `-WhatIf` first.
11. **What did nobody notice?** The **CA optimization agent** finds users and apps no policy covers and proposes policies in report-only, for a human to approve.

## 3. Architecture

See [diagram.md](diagram.md) for the Mermaid version with trust boundaries.

The interactive version ([open it in your browser](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/02-admin-rights-that-expire/architecture/solution-report.html)) draws the same architecture with the official Azure icons. Pick just-in-time admin, least privilege, the attacks stopped or watch and review. You can also step through each build phase, or play the story from Setup to Resolution.

**Read it as one rule and a witness.** The rule: nothing privileged stands. The witness: an approver, an alert and a quarterly review.

## 4. Every service and its job

| Service | Its job at Kestrel Pay | What it stops | The one setting |
|---|---|---|---|
| **Break-glass accounts + alert** (taught) | the way back in, watched | losing the tenant; a quiet use of emergency access | 2 cloud-only accounts, excluded from CA; scheduled query alert every 5 min |
| **PIM for Entra roles** (taught) | Global Admin and Privileged Role Admin only when needed | a standing admin a stolen session can use at once | max 2 h, approval, auth context c1, eligibility expires in 180 days |
| **Authentication contexts + CA** (taught) | a fresh phishing-resistant sign-in at the moment that matters | activating or changing CA from a phished session | c1 (activation), c2 (protected actions) → Phishing-resistant MFA |
| **PIM for Azure roles** (taught) | Owner on production only when needed | Owner months after the work ended | eligible until 2027-03-31; approval |
| **Azure custom role** (taught) | the contractor's real job | Owner for a restart | `sites/restart`, `slots/slotsswap`, read |
| **Administrative units** (taught) | scope the help desk; protect executives | the help desk resetting the CEO | Helpdesk Administrator at the Dublin AU; restricted management AU |
| **Defender CSPM (CIEM)** (AI) | find unused permissions | "just in case" rights | Defender CSPM plan on the subscription |
| **Access reviews** (taught, portal) | ask every quarter | eligibility nobody needs | quarterly; start with auto-apply off |
| **Protected actions** (taught, portal) | CA changes need context c2 | switching CA off with a stolen session | bind CA create, update and delete to c2 |
| **Resource lock** (taught) | stop a delete | one bad command | CanNotDelete on `rg-t102-prod` |
| **Bulk cleanup script** (the lab) | standing → eligible from a CSV | fourteen permanent Global Admins | `-WhatIf` first; evidence file |
| **CA optimization agent** (AI, portal) | find coverage gaps | gaps nobody noticed | suggestions arrive in report-only; a human approves |

## 5. Build phases

| Phase | What gets built | Deliverable | Exhibits |
|---|---|---|---|
| 1 · A way back in | break-glass check, logs, alert; Bicep resources | confidence to remove the rest | A, B, F, M |
| 2 · Entra roles just in time | PIM for GA and PRA | zero permanent GAs outside break-glass | C, G, N |
| 3 · Azure roles just in time | PIM for Owner; App Operator role | the contractor works without Owner | D, H, K |
| 4 · Blast radius | Dublin AU; restricted executives AU | help desk scoped to Dublin | — |
| 5 · Find the excess | Defender CSPM; access reviews | a list of unused rights | — |
| 6 · Guard the guards | protected actions; delete lock | CA can't be quietly switched off; delete fails | I, J |
| 7 · Keep it clean | bulk conversion; CA optimization agent | repeatable cleanup | E, L |

## 6. Exhibits

| | What was tested | Result |
|---|---|---|
| **A** | `deploy.ps1 -WhatIf` in the dev tenant | all 11 steps ran, nothing changed (2026-12-16, [dry-run-whatif.txt](../evidence/dry-run-whatif.txt)) |
| **B** | break-glass gate | PASS: 2 cloud-only accounts with active Global Admin |
| **C** | PIM policy lookup for GA and PRA | confirmed live: both policy assignments returned |
| **D** | subscription read (read-only) | 1 Owner, 0 custom roles before the lab |
| **E** | bug found by the dry run | `az --query "length(@)"` breaks on Windows (cmd.exe eats the parentheses); the scripts now count in PowerShell |
| **F** | licence preflight | Office 365 E5 alone has no Entra P1/P2 or Intune; EMS E5 added, preflight PASS |
| **G** | full check after the deploy and the portal steps | 32 PASS · 0 FAIL · 4 WARN · 3 MANUAL ([verify.txt](../evidence/live/verify.txt)) |
| **H** | contractor's Owner eligibility ends on the contract date | PASS: eligible only, ends 2027-03-31 |
| **I** | delete the payment API under the lock, as an Owner | refused: `ScopeLocked`; the app kept running ([delete-blocked.txt](../evidence/live/delete-blocked.txt)) |
| **J** | six Conditional Access permissions bound to c2 | PASS on read-back. The sign-in prompt itself was **not run**: the policy stayed in report-only |
| **K** | break it: approval off, 8 hours | 2 FAIL, then 32 PASS after the restore ([break-it-verify.txt](../evidence/live/break-it-verify.txt)) |
| **L** | bulk conversion from the CSV | 2 standing roles: one became eligible, one was removed ([deploy.txt](../evidence/live/deploy.txt)) |
| **M** | sign-in logs reach the workspace | yes, rows arrived within the hour. The break-glass alert itself was **not tested** |
| **N** | activate a role as a test user, with approval | **not run**: needs a person signing in as the test user |
| **O** | teardown | took three rounds; each fix is in the script. Read back: [teardown-readback.txt](../evidence/live/teardown-readback.txt) |

## 7. Decisions and limits
- **Seen live:** MFA and an authentication context can't both be on in PIM (`MfaAndAcrsConflict`). The delete lock also blocks
  removing role eligibility under it (`ResourceIsLocked`).
- **Defender CSPM** listed no over-permissioned identity in the first hours. CIEM needs time and real activity.
- **The optimization agent** wasn't available in the dev tenant, so its row describes the documented behaviour.
- [ADR-001](adr-001-eligible-vs-standing-admin.md): eligible PIM assignments instead of standing admins.
- [Threat notes](threat-notes.md): a STRIDE pass on privileged access.
- Real tenant, subscription and object IDs live only in the git-ignored `scripts/config.local.psd1`.
