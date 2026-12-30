# T1·22 · Click-through guide (draft)

Same end state as the scripts, step for step. When you're done, run `scripts/verify.ps1`.

> **Run in a dev or trial tenant.** Portal paths come from Microsoft Learn, checked on 2026-12-30. **Every step has its
> screenshots.** Two things weren't done live: tagging an app (Step 8) and creating the session policy (Step 9).

**Before you start:** run `scripts/deploy.ps1` once. It makes four fictional people and two groups: *T1-22 Finance desk* and *T1-22 Office
staff*. By hand: create them in the Microsoft 365 admin center, give each person an E5 licence, and make both groups mail-enabled
security groups.

Most steps start in the **Microsoft Defender portal** (security.microsoft.com). Mail settings live under **Email & collaboration**. App
settings live under **Cloud apps**.

## Step 1 · Standard preset for the office staff

*Portal first: Microsoft creates these policies only when you turn the preset on here. Code: `deploy.ps1`, Step 1 (checks it)*

1. **Email & collaboration > Policies & rules > Threat policies > Preset Security Policies**. Close the *Learn about* panel if it opens.

   ![Preset security policies page with Standard and Strict protection both off](img/t1-22-step-01-preset-page.png)
2. Under **Standard protection**, select **Manage protection settings**.
3. On **Apply Exchange Online Protection**, choose **Specific recipients**. In **Groups**, pick *T1-22 Office staff*. **Next**.

   ![Exchange Online Protection applied to the T1-22 Office staff group only](img/t1-22-step-01-recipients.png)
4. On **Apply Email & collaboration security protection**, choose **Previously selected recipients**. **Next**.

   ![Previously selected recipients chosen for Safe Links and Safe Attachments](img/t1-22-step-01-same-recipients.png)
5. Leave the **Impersonation protection** pages empty. The CFO goes in the finance desk's own policy, in Step 2.
6. On **Policy mode**, keep **Turn on the policy when finished**. On **Review**, check that both halves name only the office staff group.
   Don't add the finance desk: a preset beats a custom policy, so Step 2 would never run for them.

   ![Review page: both halves apply to one group](img/t1-22-step-01-review.png)
7. **Confirm**, wait for *Standard protection updated*, then **Done**.

   ![Standard protection is on, Strict protection is off](img/t1-22-step-01-on.png)

*Captured 2026-12-30. Portal labels move; if yours differ, look for the same setting names.*

## Step 2 · Put the CFO on the watch list

*Code: `deploy.ps1`, `Set-ProtectCfo`*

1. **Threat policies > Anti-phishing > Create**. Name: *T1-22 Protect the CFO*.
2. **Users, groups, and domains > Groups:** *T1-22 Finance desk*. These are the people who **receive** the mail.
3. Phishing threshold: **3 - More aggressive**.
4. Tick **Enable users to protect**, open **Manage sender(s)**, and add *Morgan Ellery*. This is the person being **copied**.

   ![Protected senders list with Morgan Ellery](img/t1-22-step-02-users-to-protect.png)
5. Tick **Enable domains to protect** and **Include domains I own**. Keep mailbox intelligence on, and turn on **Enable intelligence for
   impersonation protection**.
6. Actions: **Quarantine the message** for users and for domains, **Junk Email** for mailbox intelligence. Turn on the safety tips.

   ![User and domain impersonation set to quarantine](img/t1-22-step-02-actions.png)

   ![Mailbox intelligence set to Junk Email, safety tips on](img/t1-22-step-02-actions-tips.png)
7. Submit. After the test mail ([break-it.md](../break-it.md), test 1), open **Quarantine** and select the mail. *Policy name* is our policy,
   and *Detection technologies* says **Impersonation user**.

   ![Quarantined mail: caught by T1-22 Protect the CFO, detection technology Impersonation user](img/t1-22-step-02-quarantine.png)
8. Open **View impersonations** on the Anti-phishing page, then the **Users** tab.

   ![Impersonation insight: Morgan Ellery impersonated in the display name](img/t1-22-step-02-insight.png)

## Step 3 · Links and files

*Code: `deploy.ps1`, Step 3*

1. **Threat policies > Safe Links > Create**. Name: *T1-22 Safe Links*. Group: the finance desk. Turn it on for email, Teams and Office.
   Clear **Let users click through to the original URL**. The portal ticks it for you.

   ![Safe Links: click through to the original URL is off](img/t1-22-step-03-safe-links.png)
2. **Threat policies > Safe Attachments > Create**. Name: *T1-22 Safe Attachments*. Same group. Response: **Block**.

   ![Safe Attachments: detection response Block](img/t1-22-step-03-safe-attachments.png)
3. *Whole tenant:* on the Safe Attachments page, **Global settings** > turn on Defender for Office 365 for SharePoint, OneDrive and Teams.

   ![Global settings: file protection on for SharePoint, OneDrive and Teams](img/t1-22-step-03-global-settings.png)

## Step 4 · Report it, and let a person decide

*Portal only*

1. In a finance test mailbox, select the test mail that landed (break-it, test 2) and **Report > Report phishing**.
   Outlook then moves it to **Deleted Items**. That's normal.
2. In Defender, open the alert **Email reported by user as malware or phish**, then its investigation.
3. Open **Pending approval**. Read what it wants to do, then **Approve** or **Reject**. If it finds no threat, there's nothing to approve.

![Both reported emails in Submissions, User reported](img/t1-22-step-04-report.png)

![The alert raised by the report](img/t1-22-step-04-alert.png)

![The automatic investigation waiting for a decision](img/t1-22-step-04-investigation.png)

![The proposed soft delete with Approve and Reject](img/t1-22-step-04-pending.png)

![Action center history: approved by a person, completed](img/t1-22-step-04-approved.png)

## Step 5 · Send a practice phish

*Code: `deploy.ps1 -LaunchSimulation`*

1. **Email & collaboration > Attack simulation training > Simulations > Launch a simulation**.
2. Technique: **Credential Harvest**. Name: *T1-22 Practice invoice phish*.
3. Payload: filter by **Language: English** and theme **Invoice**, and pick *Outstanding Invoice*. Sign-in page: *Microsoft login page*. Many
   payloads have English names but other languages.
4. Target users: the two finance test people only. No training, and **Do not deliver notifications**. Three days.
5. Afterwards, open the report: who clicked, and who reported it.
6. To remove it early: **three dots > Cancel Simulation > Confirm**, then delete it. A running simulation can't be deleted.

![The practice phish listed as in progress in Attack simulation training](img/t1-22-step-05-running.png)

![Preview of the Outstanding Invoice payload](img/t1-22-step-05-payload.png)

![The two finance test people listed as targets](img/t1-22-step-05-targets.png)

![Report showing the message received by 2 of 2 people](img/t1-22-step-05-delivered.png)

![Report showing one of two people compromised](img/t1-22-step-05-clicked.png)

The report updates every 10 to 15 minutes at first, so a click or a report doesn't show at once.

![Report showing one person compromised and one who reported](img/t1-22-step-05-report.png)

## Step 6 · Close the side doors (whole tenant)

*Code: `deploy.ps1 -Enforce`. Write down the old values first.*

1. SharePoint admin center > **Policies > Sharing**. Move SharePoint and OneDrive from **Anyone** to **New and existing guests**.

   ![SharePoint and OneDrive sharing set to New and existing guests](img/t1-22-step-06-sharing.png)

2. Entra admin center > **External Identities > External collaboration settings**. Under **Guest invite restrictions**, pick
   **Only users assigned to specific admin roles can invite guest users**.

   ![Guest invites limited to specific admin roles](img/t1-22-step-06-invites.png)

3. On the same menu, open **Cross-tenant access settings** and read the **Default settings** tab. B2B collaboration is open both ways. Change
   it per partner, not here.

   ![Cross-tenant defaults: B2B collaboration allowed, B2B direct connect blocked](img/t1-22-step-06-cross-tenant.png)

4. Teams admin center > **Users > External access > Organization settings**. Clear **People in my org can join external meetings and
   receive new chats from users who have unmanaged Microsoft accounts**, then **Save**.

   ![Teams external access before the change: new chats from unmanaged accounts allowed](img/t1-22-step-06-teams-before.png)

   The matching command, if you have the MicrosoftTeams module:

```powershell
Set-CsTenantFederationConfiguration -AllowTeamsConsumer $true -AllowTeamsConsumerInbound $false
```

![Teams external access after the change: new chats from unmanaged accounts off](img/t1-22-step-06-teams.png)

## Step 7 · Find the apps people really use

*Portal only. Sample data: `make-sample-log.ps1`*

1. **Cloud apps > Cloud discovery > Create a new report**. Once a report exists, use **Actions > Create Cloud Discovery snapshot report**.
2. Name it *T1-22 snapshot*. Source: **Custom log format** (last in the list). Parser *T1-22 sample*, type **CSV**, delimiter **Comma**. Match
   the columns: `Timestamp` (`yyyy-MM-dd HH:mm:ss`), `SourceIP`, `DestinationIP`, `URL` (`https://www.contoso.com`), `User` (**Email**),
   `UploadBytes`, `TotalBytes`, `Action` (deny term `Blocked`). **Save**.
3. Upload `state/sample-traffic.csv`. The report shows as **Processing**, and analysis can take up to 24 hours.
4. Open the report, then **Discovered apps**, and filter **Category** by **Generative AI**. Sort by risk score and by upload.

![Custom log format with the sample columns matched](img/t1-22-step-07-custom-format.png)

![The snapshot report listed as processing](img/t1-22-step-07-processing.png)

![The snapshot report is ready](img/t1-22-step-07-ready.png)

![Dashboard of the made-up traffic: 20 apps, with generative AI on top](img/t1-22-step-07-dashboard.png)

![Generative AI apps sorted by risk score; a low score means more risk](img/t1-22-step-07-generative-ai.png)

## Step 8 · Decide, app by app

*Portal only*

1. Open an app and read its risk details. The score is Microsoft's. The decision is yours.
2. Three dots at the end of the row > **Sanctioned** or **Unsanctioned**.
3. **The tag alone blocks nothing.** If devices are in Defender for Endpoint with network protection in block mode, the block follows within
   about three hours. Without that, use **Actions > Generate block script** for your firewall.

Tags apply to the whole tenant. Write down what you tagged, so you can clear it.

![One app's risk details](img/t1-22-step-08-risk.png)

![The tag menu. No app was tagged in the live run](img/t1-22-step-08-tag.png)

## Step 9 · Control the session

*Code: `deploy.ps1`, Step 9 (the Conditional Access half). The Defender half is portal only.*

1. Entra admin center > **Conditional Access > New policy**. Users: *T1-22 Office staff*. App: Office 365 SharePoint Online. Client apps:
   Browser. **Session > Use Conditional Access App Control > Use custom policy**. State: **Report-only**.
2. Defender portal > **Cloud Apps > Policies > Policy management > Conditional Access > Create policy > Session policy**. Name: *T1-22
   Watch downloads*. Session control type: **Monitor only**.
3. While Step 9.1 is report-only, Defender keeps the form in step 2 greyed out: *You don't have any apps deployed with Conditional Access
   App Control*. To go further, turn the policy on for the test group only and sign in to SharePoint as the office test user. Not done in the live run.

![The Conditional Access policy, report-only](img/t1-22-step-09-conditional-access.png)

![Session policy form greyed out: no app deployed yet](img/t1-22-step-09-session-policy.png)

## Check, then clean up

1. `scripts/verify.ps1` ([last output](../evidence/live-16-whole-tenant-settings.txt))
2. `scripts/teardown.ps1`.
3. By hand: delete the snapshot report, clear the app tags, delete the session policy, and put Teams external access back.
