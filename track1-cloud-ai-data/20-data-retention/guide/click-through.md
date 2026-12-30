# T1·20 · Click-through guide (draft)

Same end state as the scripts, step for step. When you're done, run `scripts/verify.ps1`.

> **Run in a dev or trial tenant.** Retention settings can delete things for good. Use one test mailbox and one test site.
> **Screenshots come from a live run on 2026-12-30**, with private values pixelated. They show the objects the scripts made.
> Still to capture: scope members, simulation results, and Step 7. Portal labels move, so look for the same setting names.
> **Leave time:** up to 5 days for a scope to fill, and up to 7 days for policies and labels to apply.

**Before you start**

- You have the **Compliance Administrator** role. The reviewer needs the **Disposition Management** role. Global admins don't get
  it by default.
- Auditing is on in the tenant.
- Run `scripts/plant-before.ps1`. It makes the old one-year Teams policy, switched off.
- Upload the two files in `samples/` to the test site.

## Step 1 · Adaptive scope: who counts as a client adviser

*Code: `deploy.ps1`, Step 1*

**Where it lives:** purview.microsoft.com > **Settings** > **Roles and scopes** > **Adaptive scopes**.

1. In the Entra admin center, open the test user and set **Department** to `Client Advice`.
2. In Purview, press **Create scope**. Name it `T1-20 Client advisers`. Keep **Full directory**.
3. Choose **Users**. Add the attribute **Department**, **is equal to**, `Client Advice`. Save.
   The script writes the same rule as an advanced query: `Department -eq 'Client Advice'`.
4. Later, open the scope and press **Scope details**. Wait until the test user shows as **Added**. Purview doesn't check your spelling.

![The adaptive scope and its query, with no users yet](img/t1-20-step-01-scope.png)

The picture was taken an hour after we made the scope, so it still says **0 total**.

## Step 2 · Retention policies: keep client chats and email for seven years

*Code: `deploy.ps1`, Step 2*

**Where it lives:** Purview > **Solutions** > **Data Lifecycle Management** > **Policies** > **Retention policies**.

1. Press **New retention policy**. Name it `T1-20 Client chats 7 years`. Choose **Adaptive** and add the scope.
2. Tick **Teams chats** only.
3. Choose to **retain for a specific period**, custom, `2557` days, from when items were created. Then **delete automatically**.
4. Do it again for **Exchange mailboxes**: `T1-20 Client email 7 years`.
5. A finished policy is on. To match the script's safe default, open it and switch it off until you're ready.

**The setting that matters:** *retain, then delete*. A policy that only deletes keeps nothing.

![The four retention policies](img/t1-20-step-02-policies.png)

![The client chats policy keeps content, then deletes it after 2557 days](img/t1-20-step-02-chat-policy.png)

## Step 3 · Retention labels: one file, one rule

*Code: `deploy.ps1`, Step 3*

**Where it lives:** Purview > **Solutions** > **Records Management** > **File plan**. Disposition review is set on the label.

1. Create `T1-20 Client record 7 years`: retain 2,557 days, then **Start a disposition review**. Add the reviewer. Leave
   auto-approval off, so nothing is deleted because somebody was on holiday.
2. Create `T1-20 Marketing draft 1 year`: only delete, after 365 days.
3. Publish both: **Policies** > **Label policies** > **Publish labels**. Choose **Static**, the test mailbox and the test site only.

**Records:** a label can also mark a file as a record, which locks it. The lab leaves that off, because it makes cleaning up hard.

![The client record label: 7 years 2 days, then review required](img/t1-20-step-03-review.png)

Purview shows 2,557 days as **7 years 2 days**, because it counts a year as 365 days.

## Step 4 · Let Purview apply the labels, in simulation first

*Code: `deploy.ps1`, Step 4*

**Where it lives:** Data Lifecycle Management > **Policies** > **Label policies** > **Auto-apply a label**.

1. **By keyword:** words `"marketing draft"`, label *Marketing draft 1 year*, the test site, **simulation**.
2. **By sensitive information:** *International Banking Account Number (IBAN)*, label *Client record 7 years*, the test site, **simulation**.
3. When it's done (one or two days), open the policy and press **View simulation**. Results expire after seven days.
4. **By trainable classifier:** **portal only** in this lab. The PowerShell parameter is marked for Microsoft's own use. It also
   can't use an adaptive scope. Look at the option, then cancel.

An auto-applied label never replaces a label that's already there.

![The publish policy is on, both auto-label policies are in simulation](img/t1-20-step-04-label-policies.png)

![The client records auto-label policy, still waiting for simulation results](img/t1-20-step-04-autolabel.png)

## Step 5 · Copilot prompts and responses

*Code: `deploy.ps1`, Step 5*

1. New retention policy, **Adaptive**, the same scope. Tick **Microsoft Copilot experiences**. Retain 2,557 days, then delete.
2. Run `scripts/find-policies.ps1`. Any policy flagged **TEAMS + COPILOT** uses the old combined location. **From 15 January 2027
   Microsoft treats those as Teams only.** Copilot chats they used to cover lose that cover, old ones included.

**What it doesn't reach:** Copilot **memory**. Microsoft says retention policies and labels don't apply to it. The user deletes saved
memories, or an admin finds them with eDiscovery and removes them through Graph.

![The Copilot policy covers Microsoft Copilot experiences](img/t1-20-step-05-copilot-policy.png)

## Step 6 · Which setting wins?

*Code: `scripts/precedence.ps1`*

**Where it lives:** Data Lifecycle Management > **Policy lookup**.

1. Choose **User**, type the test user's exact email address, and search. Do the same for the site's exact address.
2. Both chat policies are listed: the new one and the forgotten one. Policy lookup lists them. It doesn't tell you the result.
3. Work it out, top to bottom:
   1. Keeping beats deleting.
   2. The longest keep wins.
   3. A label's delete beats a policy's. A policy for named people or an adaptive scope beats one for everybody.
   4. The shortest delete wins.
4. Compare with `precedence.ps1`.

![Policy lookup finds the forgotten Teams policy](img/t1-20-step-06-policy-lookup.png)

Policy lookup finds the forgotten policy, even while it's switched off. The seven-year policies weren't listed yet: their scope was still filling.

![precedence.ps1 works out which policy decides](img/t1-20-step-06-precedence.png)

![verify.ps1: 0 FAIL](img/t1-20-step-06-verify.png)

## Step 7 · Get something back

**Portal only.** Do this after the policies are on and have applied.

1. **A file:** delete a test file. First look in the site's **Recycle bin**. It holds files for 93 days.
2. **A file somebody also emptied from the recycle bin:** as site admin, open the **second-stage recycle bin**. If a policy keeps the
   file, a copy is in the hidden **Preservation Hold library**.
3. **A Teams chat:** it's gone from the app, but a kept copy is still in the mailbox. Find it in **eDiscovery**. You get
   evidence, not a chat put back into Teams.

*Screenshots pending: this step waits until the policies have applied.*

## Step 8 · Microsoft 365 Backup (optional, costs money)

**Off in this lab.** It's pay-as-you-go on an Azure subscription: $0.15 per GB per month. There's a Graph API, but the lab
only uses the portal.

**Where it lives:** admin.microsoft.com > **Settings** > **Microsoft 365 Backup**. Billing comes first.

1. Set up a SharePoint policy with the test site only.
2. Wait for a restore point, delete some test files, then restore the site.
3. **To stop paying:** removing the policy isn't enough. Old backups stay, and bill, until they expire or you offboard them.

**Retention or backup?** Retention proves what was said. Backup gets people working again. You need both.

## Clean up

*Code: `scripts/teardown.ps1`*

Remove in this order: auto-label and label policies, labels, retention policies, scope. SharePoint keeps content for another 30 days
after a policy is released.
