# T1·02 · Click-through guide

Same end state as `scripts/deploy.ps1`, step for step. Each step names its matching code. When you're done, run
`scripts/verify.ps1`: it reads the tenant back and prints PASS / FAIL / MANUAL per step, whichever path you took.

> **Run in a dev or trial tenant.** PIM settings for Global Administrator apply to the whole tenant.
> Portal menu labels move often. The paths below were followed live on 2026-12-25.

**Before you start:** the test users from `config.psd1` exist (run `deploy.ps1 -WhatIf` for the list, or create them
by hand), and you are a Global Administrator of the dev tenant and Owner of the test subscription.

> **Screenshots:** taken from the live run in a dev tenant on 2026-12-25 and redacted. Names, IDs and the tenant are
> covered. Step 11 has no agent picture: the agent wasn't offered in this tenant (see the step).

**The code path, for comparison:** `deploy.ps1` does every step below except the ones marked *portal only*.

![Terminal: deploy.ps1 runs the 11 steps](img/t1-02-step-00-deploy.png)

## Step 1 · Break-glass accounts and the sign-in alert

*Code: you create the accounts yourself (the lab never does); `bicep/main.bicep` (workspace + alert rule).*

1. **Entra admin center > Entra ID > Users > New user.** Create **two** cloud-only accounts on your `*.onmicrosoft.com` domain,
   for example `bg-01` and `bg-02`. Long random passwords, stored offline.
2. Register a **passkey (FIDO2)** on each, a different method from your other admins.
3. **Entra ID > Roles & admins > Global Administrator > Add assignments.** Assign each break-glass account as **Active, permanent**.
   This is the one place a permanent active assignment is right.

![Global Administrator, active assignments](img/t1-02-step-01-break-glass-ga-assignments.png)

4. Exclude both from every Conditional Access policy that blocks or restricts sign-in.
5. Put their UPNs in `scripts/config.local.psd1` > `BreakGlassUpns`.
6. **Azure portal > Create a resource group** `rg-t102-prod`, then deploy `bicep/main.bicep` into it (or let
   `deploy.ps1` do it). That creates the Log Analytics workspace and the alert rule **T1-02 Break-glass account signed in**
   (severity 0, every 5 minutes).

![The alert rule on the Log Analytics workspace](img/t1-02-step-01b-breakglass-alert-rule.png)

### Step 1b · Send sign-in logs to the workspace (portal only)

1. **Entra admin center > Entra ID > Monitoring & health > Diagnostic settings > Add diagnostic setting.**
2. Tick **SignInLogs**, choose **Send to Log Analytics workspace**, pick `law-t102-*`. Save.

![Diagnostic setting form: SignInLogs to the workspace](img/t1-02-step-01b-diagnostic-setting-form.png)

![The saved diagnostic setting](img/t1-02-step-01b-signin-diagnostic-setting.png)

3. Test: sign in with a break-glass account, wait up to 15 minutes, check the alert fired. Repeat at least every 90 days.
   (In our run, sign-in rows reached the workspace within the hour. The break-glass sign-in itself wasn't tested: only
   the owner of those accounts should do that.)

## Step 2 · PIM for Entra roles

*Code: `deploy.ps1` Step 2 (authentication context c1, its CA policy, five PIM rules per role, eligible assignments).*

1. **Entra ID > Conditional Access > Authentication contexts > New authentication context.** ID `c1`, name **T1-02 PIM activation**, tick
   *Publish to apps*.

![Authentication contexts: c1 and c2](img/t1-02-step-02-auth-context-c1.png)

2. **Conditional Access > New policy** "T1-02 PIM activation requires phishing-resistant MFA": Users = All, exclude
   break-glass; Target resources = **Authentication context** `c1`; Grant = **Require authentication strength:
   Phishing-resistant MFA**. State **Report-only** (switch it **On** when you're ready to enforce).

![Both lab policies in report-only](img/t1-02-step-02-ca-policies-report-only.png)

3. **ID Governance > Privileged Identity Management > Microsoft Entra roles > Settings > Global Administrator > Edit.**
   - Activation maximum duration: **2 hours**.
   - On activation, require: **Microsoft Entra Conditional Access authentication context** = `c1`.
   - **Require justification on activation**: on.
   - **Require approval to activate**: on. Approvers: group **T1-02 PIM approvers**.
   - You can't combine this with *Azure MFA*: Entra refuses both together (`MfaAndAcrsConflict`).
   - Assignment tab: **Expire eligible assignments after 180 days** (untick *Allow permanent eligible assignment*).

![Global Administrator role settings](img/t1-02-step-02-ga-pim-settings.png)

4. Repeat 3 for **Privileged Role Administrator**.
5. **PIM > Microsoft Entra roles > Assignments > Add assignments:** Global Administrator, members `t102.admin1` and
   `t102.admin2`, type **Eligible**, end date in 179 days.

![Two admins, eligible with an end date](img/t1-02-step-02-ga-eligible-assignments.png)

## Step 3 · PIM for the Azure Owner role

*Code: `deploy.ps1` Step 3 (Azure Resource Manager PIM API, not Graph).*

1. **ID Governance > Privileged Identity Management > Azure resources.** Pick the subscription, then resource group
   `rg-t102-prod`, then **Manage resource**.

![Pick the resource group in PIM](img/t1-02-step-03-pim-pick-resource-group.png)

2. **Settings > Owner > Edit:** activation maximum **2 hours**; require **MFA** and **justification**; **Require
   approval** with approvers **T1-02 PIM approvers**; eligible assignments expire.

![Owner role settings: 2 hours, MFA, approval](img/t1-02-step-03-owner-pim-settings.png)

3. **Assignments > Add:** Owner, member `t102.contractor`, **Eligible**, end date **2027-03-31** (the contract's end). Check it under
   **Resource group > Access control (IAM) > Role assignments**: State = *Eligible time-bound*.

![The contractor is eligible for Owner until 2027-03-31](img/t1-02-step-03-owner-eligible-contractor.png)

## Step 4 · Custom role instead of Owner

*Code: `bicep/modules/custom-role.bicep`.*

1. **Resource group > Access control (IAM) > Add > Add custom role.** Name **T1-02 App Operator (rg-t102-prod)**,
   assignable scope = this resource group.
2. Permissions: resource group read; App Service plan read; site read; **restart**; slots read; **slot swap**.
   No write, no delete, nothing under Microsoft.Authorization.

![The custom role: 7 permissions, no delete](img/t1-02-step-04-app-operator-permissions.png)

3. **Add role assignment:** T1-02 App Operator to `t102.contractor`.

## Step 5 · Administrative units

*Code: `deploy.ps1` Step 5.*

1. **Entra ID > Roles & admins > Admin units > Add:** **T1-02 Dublin**. Add members `t102.dublin1`, `t102.dublin2`.
2. In the AU: **Roles and administrators > Helpdesk Administrator > Add assignments:** `t102.helpdesk`. The role is
   now scoped to Dublin only.

![Dublin unit: one Helpdesk Administrator assignment](img/t1-02-step-05-dublin-au-helpdesk.png)

3. **Add** another AU: **T1-02 Executives (restricted)**, with **Restricted management administrative unit = Yes**
   (only settable at creation). Add `t102.exec1`.

![Both units: only the executives unit is restricted](img/t1-02-step-05-admin-units.png)

![The restricted setting is read-only after creation](img/t1-02-step-05-executives-restricted-au.png)

## Step 6 · Over-privilege review (portal only)

1. **Defender for Cloud > Environment settings >** the subscription: **Defender CSPM** on (it includes CIEM).
2. **Recommendations**, filter **Identity and access**: look for over-provisioned identities and subscriptions with
   more than three Owners. Right-size what you find.
   **What we saw:** about four hours after the plan was switched on, no over-permissioned identity was listed yet. CIEM
   needs time and real activity. The Owner count check in `verify.ps1` works straight away.

![Defender for Cloud recommendations on the day](img/t1-02-step-06-cspm-recommendations.png)

3. Note: Entra Permissions Management was retired on November 1, 2025. CIEM lives in Defender CSPM now.

## Step 7 · Access reviews (portal only)

1. **ID Governance > PIM > Microsoft Entra roles > Access reviews > New.** Roles: Global Administrator, Privileged Role
   Administrator. Assignment type: **eligible and active**. Frequency **quarterly**. Reviewers: selected
   group **T1-02 PIM approvers**. For the first round leave **Auto apply results** off and *If reviewers don't respond* on
   **No change**, so nobody loses a role by accident. One review is created per role.

![The access review form](img/t1-02-step-07-access-review-form.png)

![Two quarterly reviews, one per role](img/t1-02-step-07-pim-access-review.png)

2. Guests: **ID Governance > Access reviews > New access review**, Teams + Groups, guest users only, quarterly.
   Access reviews need **Entra ID Governance**.

## Step 8 · Protected actions

*Code: `deploy.ps1` Step 8 (context c2 and its CA policy). The binding below is portal only; `verify.ps1` reads it back.*

1. **Authentication contexts > New:** ID `c2`, **T1-02 Protected actions**, published.
2. **Conditional Access > New policy** "T1-02 Protected actions require phishing-resistant MFA": target **c2**,
   grant **Phishing-resistant MFA** strength, exclude break-glass. Report-only first, then **On**.
3. **Entra ID > Roles & admins > Protected actions > Add protected actions:** context `c2`, permissions
   `microsoft.directory/conditionalAccessPolicies/delete`, `.../basic/update`, `.../create`, and the
   `namedLocations` delete, update and create permissions.

![Pick the six permissions](img/t1-02-step-08-protected-actions-pick.png)

![Six protected actions bound to c2](img/t1-02-step-08-protected-actions-c2.png)

4. Test with the CA policy **On**: try to delete a report-only CA policy. Entra asks for a fresh phishing-resistant
   sign-in first. (Not run in our live test: the policy stayed in report-only, which records but doesn't ask.)

## Step 9 · Delete lock

*Code: `bicep/modules/lock.bicep`.*

1. **Resource group > Settings > Locks > Add:** name `lock-t102-production`, type **Delete**.

![The delete lock on the resource group](img/t1-02-step-09-rg-delete-lock.png)

2. Try to delete something inside it, for example the web app. Azure refuses with `ScopeLocked`, even for an Owner. A
   delete of the whole resource group fails the same way.

![Delete refused by the lock](img/t1-02-step-09-delete-blocked.png)

3. Good to know: the lock also blocks **removing role eligibility** under it (`ResourceIsLocked`). Take the lock off before
   you clean up PIM assignments on that scope.

## Step 10 · Bulk cleanup

*Code: `scripts/convert-to-eligible.ps1` + `scripts/bulk-assignments.csv`.*

The portal way is one assignment at a time: **Roles & admins > Security Reader > Assignments**, remove the active
assignment, then **PIM > Add assignments** as Eligible. The script does the CSV in one go, with `-WhatIf` first, and
writes `state/bulk-before.json` and `state/bulk-after.json`.

![Bulk conversion: before and after](img/t1-02-step-10-bulk-convert.png)

## Step 11 · Conditional Access optimization agent (portal only)

1. **Entra admin center > Agents > Conditional Access optimization agent > Start agent** (needs Security Admin the
   first time, Entra ID P1 and Security Copilot capacity).
2. Open its suggestions. New policies it suggests are created in **report-only**. Approve only what you've read.

**What we saw:** we didn't set up Security Copilot capacity, and a portal search for the agent finds only documents and
other Conditional Access pages. So this step was not run.

![A search for the agent in a tenant without Security Copilot](img/t1-02-step-11-ca-agent-search.png)

## Prove it

```powershell
.\scripts\verify.ps1
```

The first run opens its own consent window (read-only scopes). Approve it within two minutes, or it times out.

![Terminal: verify.ps1, 32 PASS and 0 FAIL](img/t1-02-step-12-verify.png)

## Teardown

1. **Entra ID > Roles & admins > Protected actions:** remove the six `c2` bindings, one at a time (so the context can be
   deleted).
2. **PIM > Microsoft Entra roles > Access reviews:** open each review > **Delete series**.
3. Delete the Entra diagnostic setting from Step 1b.
4. Run `.\scripts\teardown.ps1`. It restores the PIM settings from `state/`, takes the lock off, removes the contractor's
   eligibility, then deletes the CA policies, contexts, AUs, group, test users, custom role and resource group. It never
   touches break-glass.
5. Be patient with the test users: for a few minutes after their roles or restricted unit are gone, Entra still protects
   them (403). The script retries for you.

![Terminal: nothing from the lab is left](img/t1-02-step-13-teardown-readback.png)
