# T1·03 · Click-through guide

Same end state as the scripts, step for step. Each step names its matching code. When you're done, run
`scripts/verify.ps1`: it reads the tenant back and prints PASS / FAIL / WARN / MANUAL per step, whichever path you took.

> **Run in a dev or trial tenant.** Steps 3 and 4 change the whole tenant.
> Portal labels move often. The paths come from Microsoft Learn, checked on 2026-12-25.
> **Run live on 2026-12-25** in a dev tenant. The pictures are from that run, with names and IDs hidden.

**Before you start:** you are Global Administrator of the dev tenant and Owner of the test subscription. Run
`scripts/plant-before.ps1` to build the "before" state: three test users, a simulated AI Mail Assistant that holds their
consent, and a payroll sync app with a client secret. Before the fix, `verify.ps1` gives 10 FAIL:

![verify.ps1 before the fix](img/t1-03-step-00-verify-before.png)

## Step 1 · Find the app, and who said yes

*Code: `scripts/review-grants.ps1`*

**Where it lives:** Entra admin center (entra.microsoft.com) > left menu **Entra ID** > **Enterprise apps**.

1. Open **Enterprise apps > All applications**. Search for `T1-03 AI Mail Assistant` and open it.
2. Left menu **Security > Permissions**. Open the **User consent** tab. You see `Mail.Read` and `offline_access`, and how
   many users said yes.

![User consent on the AI app](img/t1-03-step-01-ai-app-user-consent.png)

3. Left menu **Activity > Audit logs** shows consents given on a consent screen as **Consent to application**. This
   lab's grants were written by an admin, so they appear as added grants instead.
4. Go back to **Entra ID > App registrations > All applications > T1-03 Payroll Sync > Certificates & secrets**. There's
   the other problem: a client secret, valid for two years.

![A two-year client secret, pasted into appsettings.json](img/t1-03-step-01-payroll-sync-secret.png)

One app at a time is slow. The script lists every app, sorted by risk.

![review-grants.ps1](img/t1-03-step-01-review-script.png)

## Step 2 · Cut it off

*Code: `scripts/revoke-app.ps1`*

1. **Enterprise apps > T1-03 AI Mail Assistant > Manage > Properties**. Set **Enabled for users to sign-in?** to **No**.
   **Save**. The app gets no new tokens. The page then says **Deactivated**.

![The app is switched off](img/t1-03-step-02-app-deactivated.png)

2. **Remove the consents: code only.** The portal can't revoke what users agreed to. Run `revoke-app.ps1`, or use the
   PowerShell that **Permissions > Review permissions** offers.

![revoke-app.ps1](img/t1-03-step-02-revoke-script.png)

![No user consent left](img/t1-03-step-02-consents-gone.png)

3. **Entra ID > Users > (each user) > Revoke sessions**. The script does this for you.
4. **Activity > Audit logs** keeps the record of what was granted and when. New entries can take a few minutes to show.

![Audit log of the AI app](img/t1-03-step-02-audit-log.png)

A password reset does **not** remove the app's access. An access token that's already out works until it expires.

## Step 3 · Limit what users can say yes to

*Code: `deploy.ps1`, Step 3*

**Where it lives:** Entra ID > Enterprise apps > **Security > Consent and permissions**.

1. **Permission classifications > Low**. Add Microsoft Graph `openid`, `profile`, `email`, `offline_access` and
   `User.Read`. Nothing about mail or files.

![The low impact list](img/t1-03-step-03-low-impact-list.png)

2. **User consent settings**. Choose **Allow user consent for apps from verified publishers, for selected permissions**.
   **Save**.

![Before: Microsoft manages the setting](img/t1-03-step-03-user-consent-before.png)

![After: verified publishers, low impact permissions only](img/t1-03-step-03-user-consent-after.png)

Older guides show a fourth choice, "Allow user consent for apps". Our tenant didn't offer it on 2026-12-25.

This only affects **new** consents. That's why Step 2 comes first.

### Step 3b · See the consent screen (optional, a person has to sign in)

1. Reset the password of `t103.payroll1` in **Entra ID > Users**.
2. In a private window, open this address with your own tenant ID and the app's client ID:
   `https://login.microsoftonline.com/<tenant-id>/oauth2/v2.0/authorize?client_id=<client-id>&response_type=code&redirect_uri=http://localhost&scope=openid%20offline_access%20Mail.Read`
3. Enable the app first (Step 2 switched it off), and sign in as the test user. With Step 3 in place you should be asked
   for admin approval, not offered an Accept button. Close the window, and switch the app off again.

## Step 4 · Give people somewhere to ask

*Code: `deploy.ps1`, Step 4*

1. **Consent and permissions > Admin consent settings**.
2. **Users can request admin consent to apps they are unable to consent to:** **Yes**.
3. Add at least two **reviewers**. Turn on email notifications and reminders. Requests expire after **7** days. **Save**.

![Admin consent requests on](img/t1-03-step-04-admin-consent-on.png)

It can take up to an hour. A reviewer sees the request, but also needs a role that can grant consent.
Requests arrive in **Enterprise apps > Activity > Admin consent requests**.

![The request queue, still empty](img/t1-03-step-04-requests-queue.png)

## Step 5 · An identity Azure looks after

*Code: `bicep/main.bicep`*

**Where it lives:** Azure portal (portal.azure.com) > search box at the top.

1. Search **Managed Identities > Create**. Resource group `rg-t103-wrenfield`, name `id-t103-payroll-sync`.
2. Search **Storage accounts > Create**. On **Advanced**, clear **Enable storage account key access** and **Allow enabling
   anonymous access**. Create it, then add a container called `payslips`. To check an account you already have:
   **Settings > Configuration > Allow storage account key access: Disabled**.

![Storage account keys switched off](img/t1-03-step-05-storage-keys-off.png)

3. Open the container > **Access Control (IAM) > Add role assignment > Storage Blob Data Reader > Managed identity >
   id-t103-payroll-sync**. The role is on one container, not the whole account.
4. Open the managed identity > **Azure role assignments**. One role, on one container.

![One role, one container](img/t1-03-step-05-identity-one-role.png)

   Its **Overview** page showed no object ID in our run. If you need the ID, look in the Entra admin center: **Enterprise
   apps**, filter **Application type** to **Managed Identities**.

![The managed identity](img/t1-03-step-05-managed-identity.png)

## Step 6 · The app trusts the identity, not a secret

*Code: `bicep/modules/trust.bicep`, `bicep/modules/proof.bicep`, `scripts/proof.sh`*

1. Entra admin center > **App registrations > T1-03 Payroll Sync > Certificates & secrets > Federated credentials > Add
   credential**.
2. Scenario: **Managed Identity**. Select `id-t103-payroll-sync`. Name it `id-t103-payroll-sync`. **Add**.

   ![The app trusts the managed identity](img/t1-03-step-06-federated-credential.png)

3. Check three things: the **issuer** is your tenant, the **subject** is the identity's **object ID** (not its client ID),
   the **audience** is `api://AzureADTokenExchange`. A wrong value saves without a complaint and fails at sign-in.
4. **Prove it before you delete anything.** `deploy.ps1` starts a small container that signs in both ways with no secret,
   prints PASS or FAIL, and is removed.

![deploy.ps1 with the proof run](img/t1-03-step-00-deploy.png)

5. Only then: **Certificates & secrets > Client secrets > delete** the old one.

![No client secret left, and New client secret is greyed out](img/t1-03-step-06-no-client-secret.png)

   The app keeps its one permission:

![User.Read.All and nothing else](img/t1-03-step-06-api-permissions.png)

## Step 7 · No new secrets

*Code: `deploy.ps1`, Step 7 (one app only)*

**Where it lives:** Entra ID > Enterprise apps > **Security > Application policies**.

1. Select **Block password addition**. "Password" here means a client secret.

![Application policies](img/t1-03-step-07-application-policies.png)

2. Set **Status** to **On**.
3. **For the lab, same as the script:** **Mode: Enforce mode**. **Applies to: Select applications > Add applications >
   T1-03 Payroll Sync**. **Save and close**.

![The policy, on one app](img/t1-03-step-07-block-password-on.png)

   **For a real tenant:** start with **All applications** and **Report mode (log but don't block)**. Stay there for a few
   weeks and read what it would have blocked. Then exclude the apps that still need a secret, and enforce.

Back on the app's **Certificates & secrets** page, **New client secret** is greyed out. The message says "tenant-wide
policy", even when the policy covers this one app. Prove it with `verify.ps1 -TrySecret`: Entra refuses the new secret with
`CredentialTypeNotAllowedAsPerAppPolicy`.

![verify.ps1 -TrySecret](img/t1-03-step-10-verify.png)

## Step 8 · Conditional Access for the app itself (optional, extra licence)

*Code: `deploy.ps1`, Step 8, with `EnableWorkloadIdCa = $true`*

Needs **Microsoft Entra Workload ID Premium**. Without it, read this step and skip it.

1. **Entra ID > Conditional Access > Named locations > IP ranges location**. Add the public addresses the app calls from.
2. **Policies > New policy**. Under **Users or workload identities**, switch to **Workload identities**, then **Select
   service principals > T1-03 Payroll Sync**.
3. **Target resources: All resources. Network: Any**, excluding the named location. **Grant: Block access**.
4. **Report-only. Create**. Read the results in **Sign-in logs > Service principal sign-ins** before you turn it on.

It covers apps registered in **your** tenant. It does not cover managed identities or other companies' apps.

## Step 9 · App governance (portal only)

*Portal only: no supported cmdlet found as of 2026-12-25.*

**Where it lives:** Microsoft Defender portal (security.microsoft.com).

1. **Settings > Cloud Apps > App governance > Service status > Turn on app governance**. Then sign in again. Allow up to 10
   hours.

![App governance, before](img/t1-03-step-09-app-governance-off.png)

![App governance is on](img/t1-03-step-09-app-governance-on.png)

2. Come back later: **SaaS security > App governance > Overview**. We looked two and a half days later:

![Four apps found, one overprivileged](img/t1-03-step-09-gov-overview.png)

3. Tab **Entra ID**, then click the AI app. **Risk score** says why, and **Permissions** shows the one that matters: `Mail.Read`, not in use.

![36: unused permissions, medium access, unverified publisher](img/t1-03-step-09-gov-risk.png)
![Mail.Read, never used](img/t1-03-step-09-gov-permissions.png)

4. **Check this against Entra.** The list says "Enabled" and "User (3)":

![This app was cut off two days earlier](img/t1-03-step-09-gov-apps.png)

   In Entra, the same app is switched off and has 0 consents (Step 2). This page was more than two days behind. So use it to **find** apps,
   and use Entra or `review-grants.ps1` to **prove** that one is gone. ([output](../evidence/live/app-governance.txt))

5. Tab **Policies > Create new policy > Permissions > Overprivileged app**. Under **Actions**, leave **Disable app** unticked: that's "alerts only". Then **Status: Active > Next**.

![The template](img/t1-03-step-09-gov-template.png)
![Unticked = alerts only](img/t1-03-step-09-gov-action.png)
![Review. Submit makes it live](img/t1-03-step-09-gov-review.png)

   We stopped on this page and pressed **Cancel**, so we haven't seen the alert itself.

A policy can also disable an app by itself. Turn that on only when you trust the alerts: it can stop a real integration.

## Teardown

Run `scripts/teardown.ps1`. It asks once, restores the tenant settings it saved, and removes the lab's apps, users and
resource group. **If your tenant used to allow consent for all apps, leave Step 3 on instead of restoring it.**

![Every saved setting is back](img/t1-03-teardown.png)

App governance stays on until you turn it off: **Settings > Cloud Apps > App governance > Service status > Turn off app
governance**.
