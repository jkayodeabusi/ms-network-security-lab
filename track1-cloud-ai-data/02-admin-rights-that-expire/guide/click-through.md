# T1·02 · Click-through guide

Same end state as `scripts/deploy.ps1`, step for step. Each step names its matching code. When you're done, run
`scripts/verify.ps1`: it reads the tenant back and prints PASS / FAIL / MANUAL per step, whichever path you took.

> **Run in a dev or trial tenant.** PIM settings for Global Administrator apply to the whole tenant.
> Portal menu labels move often. The paths below were written on 2026-12-14; CHECK them on the day you record.

**Before you start:** the test users from `config.psd1` exist (run `deploy.ps1 -WhatIf` for the list, or create them
by hand), and you are a Global Administrator of the dev tenant and Owner of the test subscription.

> **Screenshots: pending.** This lab hasn't been deployed yet, and the screenshots are taken after the first deploy so
> every page shows the lab's real objects (never an empty page). The list below is what will be captured; each image
> is embedded under its step, redacted, once the lab runs. Until then, follow the click paths as written.

### Screenshot list

| Step | File | Shows | Status |
|---|---|---|---|
| 01 | `img/t1-02-step-01-break-glass-ga-assignments.png` | Global Administrator assignments: the two break-glass accounts, Active, permanent | pending |
| 01b | `img/t1-02-step-01b-signin-diagnostic-setting.png` | Entra diagnostic setting: SignInLogs to law-t102-* | pending |
| 01b | `img/t1-02-step-01b-breakglass-alert-rule.png` | Log Analytics alert rule: every break-glass sign-in, every 5 minutes | pending |
| 02 | `img/t1-02-step-02-auth-context-c1.png` | Authentication contexts: c1 T1-02 PIM activation, published | pending |
| 02 | `img/t1-02-step-02-ga-pim-settings.png` | PIM role settings for Global Administrator: 2 h, approval, context c1 | pending |
| 02 | `img/t1-02-step-02-ga-eligible-assignments.png` | Global Administrator: t102.admin1 Eligible, no Active members besides break-glass | pending |
| 03 | `img/t1-02-step-03-owner-pim-settings.png` | PIM for Azure resources, Owner on rg-t102-prod: 2 h, approval | pending |
| 03 | `img/t1-02-step-03-owner-eligible-contractor.png` | Owner: t102.contractor Eligible, ends 2027-03-31 | pending |
| 04 | `img/t1-02-step-04-app-operator-permissions.png` | Custom role T1-02 App Operator: restart, slot swap, read | pending |
| 05 | `img/t1-02-step-05-dublin-au-helpdesk.png` | Administrative unit T1-02 Dublin: Helpdesk Administrator scoped to the AU | pending |
| 05 | `img/t1-02-step-05-executives-restricted-au.png` | T1-02 Executives: Restricted management = Yes | pending |
| 06 | `img/t1-02-step-06-cspm-identity-recommendations.png` | Defender for Cloud recommendations filtered to Identity and access | pending |
| 07 | `img/t1-02-step-07-pim-access-review.png` | Access review for the privileged roles: quarterly, auto-apply | pending |
| 08 | `img/t1-02-step-08-protected-actions-c2.png` | Protected actions: CA create/update/delete bound to c2 | pending |
| 09 | `img/t1-02-step-09-rg-delete-lock.png` | Resource group Locks: lock-t102-production, Delete | pending |
| 09 | `img/t1-02-step-09-delete-blocked.png` | Delete attempt on rg-t102-prod refused by the lock | pending |
| 10 | `img/t1-02-step-10-bulk-convert-whatif.png` | convert-to-eligible.ps1 -WhatIf output (terminal) | pending |
| 11 | `img/t1-02-step-11-ca-agent-suggestions.png` | CA optimization agent suggestions, new policies in report-only | pending |

## Step 1 · Break-glass accounts and the sign-in alert

*Code: you create the accounts yourself (the lab never does); `bicep/main.bicep` (workspace + alert rule).*

1. **Entra admin center > Users > New user.** Create **two** cloud-only accounts on your `*.onmicrosoft.com` domain,
   for example `bg-01` and `bg-02`. Long random passwords, stored offline.
2. Register a **passkey (FIDO2)** on each, a different method from your other admins.
3. **Roles & admins > Global Administrator > Add assignments.** Assign each break-glass account as **Active, permanent**.
   This is the one place a permanent active assignment is right.
4. Exclude both from every Conditional Access policy that blocks or restricts sign-in.
5. Put their UPNs in `scripts/config.local.psd1` > `BreakGlassUpns`.
6. **Azure portal > Create a resource group** `rg-t102-prod`, then deploy `bicep/main.bicep` into it (or let
   `deploy.ps1` do it). That creates the Log Analytics workspace and the alert rule **T1-02 Break-glass account signed in**
   (severity 0, every 5 minutes).

### Step 1b · Send sign-in logs to the workspace (portal only)

1. **Entra admin center > Monitoring & health > Diagnostic settings > Add diagnostic setting.**
2. Tick **SignInLogs**, choose **Send to Log Analytics workspace**, pick `law-t102-*`. Save.
3. Test: sign in with a break-glass account, wait up to 15 minutes, check the alert fired. Repeat at least every 90 days.

## Step 2 · PIM for Entra roles

*Code: `deploy.ps1` Step 2 (authentication context c1, its CA policy, five PIM rules per role, eligible assignments).*

1. **Protection > Conditional Access > Authentication contexts > New.** ID `c1`, name **T1-02 PIM activation**, tick
   *Publish to apps*.
2. **Conditional Access > New policy** "T1-02 PIM activation requires phishing-resistant MFA": Users = All, exclude
   break-glass; Target resources = **Authentication context** `c1`; Grant = **Require authentication strength:
   Phishing-resistant MFA**. State **Report-only** (switch it **On** when you're ready to enforce).
3. **ID Governance > Privileged Identity Management > Microsoft Entra roles > Settings > Global Administrator > Edit.**
   - Activation maximum duration: **2 hours**.
   - On activation, require: **Microsoft Entra Conditional Access authentication context** = `c1`.
   - **Require justification on activation**: on.
   - **Require approval to activate**: on. Approvers: group **T1-02 PIM approvers**.
   - Assignment tab: **Expire eligible assignments after 180 days** (untick *Allow permanent eligible assignment*).
4. Repeat 3 for **Privileged Role Administrator**.
5. **PIM > Microsoft Entra roles > Assignments > Add assignments:** Global Administrator, members `t102.admin1` and
   `t102.admin2`, type **Eligible**, end date in 179 days.

## Step 3 · PIM for the Azure Owner role

*Code: `deploy.ps1` Step 3 (Azure Resource Manager PIM API, not Graph).*

1. **PIM > Azure resources >** select the subscription, then resource group `rg-t102-prod`.
2. **Settings > Owner > Edit:** activation maximum **2 hours**; require **MFA** and **justification**; **Require
   approval** with approvers **T1-02 PIM approvers**; eligible assignments expire.
3. **Assignments > Add:** Owner, member `t102.contractor`, **Eligible**, end date **2027-03-31** (the contract's end).

## Step 4 · Custom role instead of Owner

*Code: `bicep/modules/custom-role.bicep`.*

1. **Resource group > Access control (IAM) > Add > Add custom role.** Name **T1-02 App Operator (rg-t102-prod)**,
   assignable scope = this resource group.
2. Permissions: resource group read; App Service plan read; site read; **restart**; slots read; **slot swap**.
   No write, no delete, nothing under Microsoft.Authorization.
3. **Add role assignment:** T1-02 App Operator to `t102.contractor`.

## Step 5 · Administrative units

*Code: `deploy.ps1` Step 5.*

1. **Roles & admins > Admin units > Add:** **T1-02 Dublin**. Add members `t102.dublin1`, `t102.dublin2`.
2. In the AU: **Roles and administrators > Helpdesk Administrator > Add assignments:** `t102.helpdesk`. The role is
   now scoped to Dublin only.
3. **Add** another AU: **T1-02 Executives (restricted)**, with **Restricted management administrative unit = Yes**
   (only settable at creation). Add `t102.exec1`.

## Step 6 · Over-privilege review (portal only)

1. **Defender for Cloud > Environment settings >** the subscription: **Defender CSPM** on (it includes CIEM).
2. **Recommendations**, filter **Identity and access**: look for over-provisioned identities and subscriptions with
   more than three Owners. Right-size what you find.
3. Note: Entra Permissions Management was retired on November 1, 2025. CIEM lives in Defender CSPM now.

## Step 7 · Access reviews (portal only)

1. **PIM > Microsoft Entra roles > Access reviews > New.** Roles: Global Administrator, Privileged Role
   Administrator. Assignment type: **eligible and active**. Frequency **quarterly**. Reviewers: managers, fallback
   **T1-02 PIM approvers**.
2. Guests: **ID Governance > Access reviews > New access review**, Teams + Groups, guest users only, quarterly.
   Access reviews need **Entra ID Governance**.

## Step 8 · Protected actions

*Code: `deploy.ps1` Step 8 (context c2 and its CA policy). The binding below is portal only; `verify.ps1` reads it back.*

1. **Authentication contexts > New:** ID `c2`, **T1-02 Protected actions**, published.
2. **Conditional Access > New policy** "T1-02 Protected actions require phishing-resistant MFA": target **c2**,
   grant **Phishing-resistant MFA** strength, exclude break-glass. Report-only first, then **On**.
3. **Roles & admins > Protected actions > Add protected actions:** context `c2`, permissions
   `microsoft.directory/conditionalAccessPolicies/delete`, `.../basic/update`, `.../create`, and the
   `namedLocations` delete, update and create permissions.
4. Test with the CA policy **On**: try to delete a report-only CA policy. Entra asks for a fresh phishing-resistant
   sign-in first.

## Step 9 · Delete lock

*Code: `bicep/modules/lock.bicep`.*

1. **Resource group > Locks > Add:** name `lock-t102-production`, type **Delete**.
2. Try to delete the resource group: it fails as a whole.

## Step 10 · Bulk cleanup

*Code: `scripts/convert-to-eligible.ps1` + `scripts/bulk-assignments.csv`.*

The portal way is one assignment at a time: **Roles & admins > Security Reader > Assignments**, remove the active
assignment, then **PIM > Add assignments** as Eligible. The script does the CSV in one go, with `-WhatIf` first, and
writes `state/bulk-before.json` and `state/bulk-after.json`.

## Step 11 · Conditional Access optimization agent (portal only)

1. **Entra admin center > Agents > Conditional Access optimization agent > Start agent** (needs Security Admin the
   first time, Entra ID P1 and Security Copilot capacity).
2. Open its suggestions. New policies it suggests are created in **report-only**. Approve only what you've read.

## Prove it

```powershell
.\scripts\verify.ps1
```

## Teardown

1. **Roles & admins > Protected actions:** remove the `c2` bindings (so the context can be deleted).
2. Delete the Entra diagnostic setting from Step 1b.
3. Run `.\scripts\teardown.ps1`. It restores the PIM settings from `state/`, deletes the CA policies, contexts, AUs,
   group and test users, then the lock, the custom role and the resource group. It never touches break-glass.
