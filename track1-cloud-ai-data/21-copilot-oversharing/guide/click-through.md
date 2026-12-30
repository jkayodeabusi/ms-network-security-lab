# T1·21 · Click-through guide

Same end state as the scripts, step for step. Each step names its matching code. When you're done, run `scripts/verify.ps1`.

> **Run in a dev or trial tenant.** Parts of Steps 3, 4 and 5 are tenant-wide, and are marked.
> **Draft: screenshots are pending.** The scripts for Steps 0 to 3 ran live on 2026-12-30; the clicks haven't been walked through yet. Portal paths come from Microsoft Learn, checked on 2026-12-30. The shot
> list is at the end.

**Before you start:** Microsoft 365 E5 or the Purview Suite (a trial is fine). Roles: SharePoint Administrator, Compliance Administrator (DSPM), AI Administrator
(Copilot settings), Office Apps Administrator (web search). One pilot user who isn't an admin. **Start Step 1 early:** the first DSPM
results take 4 days.

## Step 0 · Plant the problem

*Code: `plant-site.ps1`, `plant-graph.ps1`*

1. **SharePoint admin center** > **Sites** > **Active sites** > **Create**. Make a team site without a group: `T1-21 People team`, address `t1-21-people-team`.
2. **Entra admin center** > **Groups** > **All groups** > **New group**. Make two security groups: `T1-21 Payroll` and `T1-21 Copilot pilot`.
3. Upload `samples/salary-review-2027.csv` to the site's **Documents**.
4. On the site: **Settings** (gear) > **Site permissions** > **Advanced permissions settings** > the Visitors group > **New**. Add `Everyone except external users`.

## Step 1 · Find what everyone can open

*Code: `find-oversharing.ps1` covers the site level. The DSPM part is portal only (no supported cmdlet found, 2026-12-30).*

**Where it lives:** Purview portal (purview.microsoft.com) > **DSPM** > **Discover** > **Data risk assessments**.

1. On the **Microsoft 365** tab, look at the **Default assessment**. It covers the 100 most used sites, every week. A new lab site may not be in it.
2. **Create custom assessment**. Pick the lab site. Leave item-level scanning off: it needs an app with wide permissions.
3. Wait at least 48 hours. Open the result, pick the site, and read **Identify**, **Protect** and **Monitor**.
4. With SharePoint Advanced Management: **SharePoint admin center** > **Reports** > **Data access governance** shows the same problem from SharePoint's side. You can start a **site access review** there. **It emails the site owner.**

## Step 2 · Payroll in, everyone out

*Code: `deploy.ps1`, Step 2*

1. On the site: **Site permissions** > **Advanced permissions settings** > the Visitors group.
2. Add `T1-21 Payroll`.
3. Remove `Everyone except external users`.

Check it: **Site permissions** > **Advanced permissions settings** > **Check Permissions**. Type the pilot user's name and click **Check Now**. Before the fix it says **Read**, given through the Visitors group. After it, **None**.

This is the fix. Everything after it is a safety net.

## Step 3 · Stop it drifting back

*Code: `deploy.ps1`, Step 3*

1. **SharePoint admin center** > **Active sites** > the lab site > **Settings**. External sharing: **Only people in your organization**.
2. In the same place, set the default sharing link to **Specific people**.
3. **Tenant-wide, PowerShell only here:** `deploy.ps1 -Enforce` hides *Everyone except external users* in the people picker.

## Step 4 · Two more locks (needs SharePoint Advanced Management)

*Code: `deploy.ps1`, Step 4, with `HasSam = $true`*

1. **Active sites** > the lab site > **Settings** > **Restrict content from Microsoft Copilot**: **On**. Save.
   People who have access keep it. Copilot and company-wide search stop discovering the site. Use it while you review, not for ever.
2. **Tenant-wide:** **Policies** > **Access control** > **Site-level access restriction** > **Allow access restriction**. Save, and wait up to an hour.
3. **Active sites** > the lab site > **Settings** > **Restricted site access**: on, with `T1-21 Payroll`.

## Step 5 · Copilot settings for the tenant

*Portal only (no supported cmdlet found, 2026-12-30). Tenant-wide. Write down the old value before you change anything.*

**Where it lives:** Microsoft 365 admin center (admin.microsoft.com) > **Copilot** > **Settings**. What you see depends on your licences.

1. **Web search:** follow the link to Cloud Policy (config.office.com). Create a policy for the pilot group: **Allow web search in Copilot** > **Enabled** > option **Disabled in Microsoft 365 Copilot Work mode, Enabled in Microsoft 365 Copilot Web mode and Microsoft 365 Copilot Chat**.
2. **Outside AI providers:** **Data access** > **AI providers operating as independent processors**, and **View all** > **AI providers operating as Microsoft subprocessors**. The first kind works under its own terms, the second under Microsoft's.
3. **Self-service purchases:** **User access** > **Microsoft Copilot self-service purchases**. Decide whether people can buy or try Copilot themselves.
4. **Preview features:** **View all** > **Copilot Frontier**. Choose who gets them.
5. **Cowork:** look, don't build. Access comes from a **spending policy**, which can cost money. The old **Agents > All Agents > Cowork** entry no longer changes anything.

## Step 6 · Licences, last

*Code: `assign-licences.ps1`*

1. Run `verify.ps1`. Carry on only with 0 FAIL.
2. **Microsoft 365 admin center** > **Billing** > **Licenses** > Microsoft 365 Copilot > **Groups** > assign to `T1-21 Copilot pilot`.

Agent 365 and Copilot Studio are licensed separately. Agent 365 is in E7, not E5.

## Step 7 · Keep watching

*Code: `usage.ps1`*

1. **Microsoft 365 admin center** > **Copilot** > **Overview** > **Security**: oversharing and data protection.
2. **Reports** > **Usage** > Microsoft 365 Copilot: who uses it, and in which apps.
3. **Purview portal** > **DSPM**: AI activity and recommendations. It stays empty until somebody with a Copilot licence uses Copilot.

## Shot list

Pending. Save as `guide/img/t1-21-<name>.png`, redacted.

| Step | Shots |
|---|---|
| 0 | `step-00-everyone-in-visitors`, `step-00-replay-exposed` |
| 1 | `step-01-find`, `step-01-dspm-default`, `step-01-dspm-custom`, `step-01-dspm-site-protect`, `step-01-dag-report` (SAM) |
| 2 | `step-02-visitors-after`, `step-02-replay-not-exposed` |
| 3 | `step-03-sharing`, `step-03-people-picker` |
| 4 | `step-04-restrict-copilot`, `step-04-allow-restriction`, `step-04-restricted-access` (SAM) |
| 5 | `step-05-copilot-settings`, `step-05-web-search-policy`, `step-05-ai-providers`, `step-05-self-service`, `step-05-frontier`, `step-05-cowork` |
| 6 | `step-06-gate-closed`, `step-06-gate-open`, `step-06-group-licence` (Copilot licence) |
| 7 | `step-07-security`, `step-07-usage`, `step-07-dspm-activity` |
| Break-it | `break-it-verify`, `break-it-replay`, `break-it-gate` |
