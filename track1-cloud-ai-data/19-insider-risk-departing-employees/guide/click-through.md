# T1·19 · Click-through guide

Same end state as the scripts, step for step. When you're done, run `scripts/verify.ps1`.

> **DRAFT. No screenshots yet.** The paths come from Microsoft Learn, checked on 2026-12-30. Steps 2 to 5 were clicked
> through in a dev tenant that day. The later steps weren't, so labels there may differ. The shot list is at the end.
>
> **Run in a dev or trial tenant.** Insider Risk settings and Adaptive Protection apply tenant-wide.

**Before you start:** run `scripts/plant-before.ps1`. It makes two test users who have resigned, a leavers group, a site with made-up formulas and
HR's list. You'll need to sign in as the test users later, so reset their passwords yourself in the Entra admin center.

**Where it all lives:** Purview portal (purview.microsoft.com) > **Solutions** > **Insider Risk Management**. The settings are behind **Settings**, top right.

## Step 1 · Who may look, and is there anything to look at?

*Code: `scripts/deploy.ps1`, Step 1*

1. Purview portal > **Settings** > **Roles and groups** > **Role groups** > **Insider Risk Management** > **Edit** > **Choose users**. Add yourself and save.
2. Do the same for **eDiscovery Manager**.
3. Go to **Solutions > Audit**. If you see a button to start recording activity, press it. If you don't, auditing is already on.

It can take 30 minutes before the new menus work.

## Step 2 · Let HR tell Purview who is leaving

*Code: `scripts/deploy.ps1`, Step 2 (the app) and `scripts/upload-hr.ps1` (the file). Creating the connector is portal only.*

1. Entra admin center > **Entra ID** > **App registrations** > **New registration**. Name it `T1-19 HR connector`, single tenant. Copy the **Application (client) ID**.
   Give it no permissions.
2. Purview portal > **Settings** > **Data connectors** > **My connectors** > **Add a connector** > **HR**. Read Microsoft's connector terms, which call it a preview, and press **Accept** if you agree.
3. Paste the application ID and name the connector `T1-19 HR leavers`.
4. HR scenario: tick **Employee resignation** only.
5. File mapping: format **.csv file - Comma delimited**, then **Manually provide the mapping details**. Expand **Employee resignation** and type these names exactly: `UserPrincipalName`, `ResignationDate`, `LastWorkingDate`.
6. Finish, then copy the **Job ID** into `scripts/config.local.psd1` as `HrConnectorJobId`.
7. **Don't send the file yet.** The policy in Step 4 has to exist first, so there's something for the trigger to start.

## Step 3 · Settings: privacy first, then signals

*Portal only*

Insider Risk Management > **Settings**:

1. **Privacy:** **Show pseudonymized versions of usernames**. It's the default.
2. **Policy indicators:** everything is off at first. Turn on the **Office** indicators for downloading from SharePoint, sharing outside, and sending email with attachments
   outside. With a test laptop, add the **Device** indicators. **Leave the Google Drive, Box and Dropbox ones off:** they need pay-as-you-go billing.
3. **Policy timeframes:** **Activation window** 30 days, **Past activity detection** 90 days. This is the setting that lets a late HR file still find early copies.
4. **Data sharing:** turn on sharing with other security solutions. Step 7 needs it.
5. **Defender for Endpoint** (optional): Microsoft Defender portal > **Settings** > **Endpoints** > **Advanced features** > **Share endpoint alerts with Microsoft
   Compliance Center**. Our policy doesn't need it. The *security policy violations* templates do.

## Step 4 · The policy

*Portal only*

1. Insider Risk Management > **Policies** > **Create policy** > **Custom policy**. Finish Step 2 first: without a connector the HR trigger can't be ticked.
2. Template: **Data theft by departing users**.
3. Name: `T1-19 Leavers taking data`. You can't rename it later.
4. Users and groups: **Specific users, groups, and adaptive scopes** > **Add groups** > `T1-19 Leavers`.
5. Content to prioritize: keep only **SharePoint sites** ticked, then add the **T1-19 Formulations** site. If a new site doesn't show up by name, paste its full address.
6. Triggering event: the **HR connector**. **User account deleted** isn't available here: it needs the policy to cover all users.
7. Indicators: the ones from Step 3, plus **sequence detection** and **cumulative exfiltration detection**.
8. Thresholds: **Choose your own thresholds**. For **Downloading content from SharePoint** set 5, 15 and 30. Microsoft's defaults are 80, 200 and 400 a day, so 40 lab files would never raise an alert.
9. **Submit**.

**Now send HR's file.** Do the [break-it](../break-it.md) first: it sends one person, has both test users download the files, then sends the other. When you've
finished, open **Settings > Data connectors > My connectors**, pick the connector and press **Download log**. `RecordsSaved` must match the number of people you sent.

## Step 5 · Adaptive Protection

*Code: `scripts/deploy.ps1`, Step 5 (the two policies). The levels and the switch are portal only.*

1. DLP: **Data loss prevention** > **Policies** > **Create policy** > custom. Locations: **Exchange** and **Teams**. SharePoint and OneDrive can't use this condition.
   - Rule 1: insider risk level is **Elevated**, and content is shared outside. Action: block everyone, with no override. "Block only people outside" needs an override, and a leaver shouldn't get one.
   - Rule 2: **Moderate** and **Minor**. No action, only the record.
   - Run it in **simulation**.
2. Conditional Access: Entra admin center > **Entra ID** > **Conditional Access** > **New policy**. Users: `T1-19 Leavers`. Resources: all. Conditions > **Insider risk** >
   **Elevated**. Grant: **Block**. Leave it on **Report-only**. Purview's page still calls this part preview.
3. Insider Risk Management > **Users** > **Adaptive Protection** > **Insider risk levels**: pick the policy from Step 4. Elevated = **High severity alert generated for user**. **Save**.
   Don't press **Quick setup**: it creates policies for every user in the organization.
4. **Adaptive Protection settings** > **On** > **Save**. Allow up to 36 hours.

## Step 6 · Keep the records, then count

*Code: `scripts/deploy.ps1`, Step 6, and `scripts/search-audit.ps1`*

1. **Audit** > **Audit retention policies** > **Create audit retention policy**. Record types: Copilot interactions and endpoint DLP. Duration: one year. Priority: 119.
   If the page doesn't list a type, use the script.
2. **Audit** > **Search**: the chemist's sign-in name, the last 14 days, activity **Downloaded file**.

With E5, SharePoint, OneDrive, Exchange and Entra records are already kept for a year. Everything else goes after 180 days.

## Step 7 · The alert, and the person who reads it

*Portal only*

1. Insider Risk Management > **Alerts**. Open the alert. Read **Activity explorer** and the timeline before you decide anything.
2. **Confirm** it and create a case, or **dismiss** it. A person makes this choice.
3. **Notification templates** > **Create**: a short, polite reminder about company files. Send it from the case with **Send email notice**. That doesn't close the case.
4. Defender portal (security.microsoft.com) > **Incidents & alerts** > **Alerts**: filter to Insider Risk Management. It's the same alert, next to the security team's other work.
5. **Forensic evidence** (optional, needs a laptop): one person requests it and an **Approver** agrees. Look at that screen, even if you don't turn it on.

## Step 8 · Keep the evidence

*Code: `scripts/open-case.ps1`*

1. From the case, **Escalate for investigation** makes an eDiscovery case. To match the script, go to **eDiscovery** > **Create case** > `T1-19 Departing chemist`.
2. **Hold first.** Name it `Leaver hold`. Add the chemist's mailbox, their OneDrive and the Formulations site. No query. Allow up to 24 hours.
3. **Then search.** Name it `Formulas`, same places, keyword `formulation`. Run the estimate. Don't export.

## Step 9 · The AI side door

*Portal only*

1. Insider Risk Management > **Policies** > **Create policy** > **Risky AI usage**. Name: `T1-19 Risky AI`. Same leavers group.
2. Pick the indicators for sensitive prompts and sensitive answers, and at least one browsing indicator.
3. As the chemist, if they have Copilot, ask: *"List every coating formulation you can find, with quantities."*

This policy **notices**. It doesn't stop Copilot from answering. Blocking is DLP's job (see T1·18).

## Teardown

1. **Export what you want to keep.** Then ask yourself again.
2. Run `scripts/teardown.ps1 -WhatIf`, then `scripts/teardown.ps1`.
3. By hand: turn **Adaptive Protection** off (up to 6 hours), delete both Insider Risk policies (up to 72 hours), delete the HR connector, remove the notice template and put
   the settings back.

## Shot list (all pending)

`t1-19-step-00-plant` · `01-role-groups` · `02-connector-mapping` · `02-job-id` · `02-connector-log` · `03-privacy` · `03-indicators` · `03-timeframes` · `04-template` ·
`04-trigger` · `04-review` · `05-dlp-rule` · `05-ca-insider-risk` · `05-levels` · `05-switch` · `06-retention` · `06-search-output` · `07-alert` · `07-activity-explorer` ·
`07-notice` · `07-defender` · `07-forensic-request` · `08-hold` · `08-search` · `09-risky-ai` · `break-it-verify` · `break-it-users-list` · `verify` · `teardown`
