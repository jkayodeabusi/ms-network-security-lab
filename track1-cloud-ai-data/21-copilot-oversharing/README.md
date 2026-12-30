# T1·21 · Preparing Microsoft 365 for Copilot by Fixing Oversharing with Purview DSPM for AI

**Find what everyone can open, close it, and only then hand out Copilot.** Track 1 · data security.

- [Click-through guide](guide/click-through.md)
- [Break it](break-it.md)

**Status: partly run live on 2026-12-30.** Steps 0 to 3 ran in a dev tenant: `verify.ps1` went from 3 FAIL to 0 FAIL, and SharePoint's
Check Permissions page went from Read to None for an ordinary user ([live run](evidence/live-run.txt)). The first fix didn't work, and
`verify.ps1` caught it. Not run live: `replay.ps1`, Step 4 (needs a licence), Steps 5 to 7 and the break-it.
Still to do: the rest of the live run, screenshots, architecture pack, script and teleprompter.

> **COST / LICENCE**
> - **Steps 0 to 3** need SharePoint Online and the SharePoint Administrator role. No Copilot licence.
> - **DSPM (Step 1)** needs Microsoft 365 E5 or the Purview Suite.
> - **Step 4** needs SharePoint Advanced Management: one assigned Copilot licence, the SAM Plan 1 add-on, or Microsoft 365 E7.
>   **E5 alone doesn't include it.** It's off by default (`HasSam`).
> - **Step 6** uses Copilot licences you already own. It never buys any, and it's off by default (`EnableLicence`).
> - No Azure resources.
> - **Dev or trial tenant only.** `deploy.ps1` touches the lab site only. `-Enforce` also changes tenant-wide settings.

## The problem

Averill Stroud (fictional) is a 5,000-person professional services firm buying Microsoft 365 Copilot. In the pilot, a consultant asks about
pay bands, and Copilot answers from the salary review. Nobody hacked anything. The file sits on a site that "Everyone except external
users" can read, and has done for years. Copilot shows people only what they can already open. It just finds it faster.

So: **how do we fix what's open before 5,000 people get a tool that finds it?**

## What hands off to what

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Purview DSPM data risk assessment | Finds sensitive files that too many people can open | A list of sites |
| 2 | SharePoint permissions | Payroll in, everyone out. **The real fix** | A site only payroll can read |
| 3 | SharePoint sharing settings | Stops it drifting back | Links to named people |
| 4 | Restricted Content Discovery | Hides a site from Copilot while it's being reviewed. Permissions don't change | Time to review |
| 4 | Restricted Access Control | Keeps everyone but payroll out, whatever gets shared later | A second lock |
| 5 | Copilot settings | Web search, outside AI providers, Cowork | A tenant that's ready |
| 6 | Group licensing, behind a gate | No licence until `verify.ps1` shows 0 FAIL | Copilot for the pilot group |
| 7 | Copilot controls and DSPM | Usage, cost and risky prompts | The next site to fix |

## Run it

```powershell
# 1. Create scripts/config.local.psd1 (git-ignored): TenantName, TenantId, OperatorUpn, PilotUser
.\scripts\plant-site.ps1            # the open site
.\scripts\plant-graph.ps1           # two groups and a made-up salary file
.\scripts\find-oversharing.ps1      # read-only
.\scripts\replay.ps1                # sign in as the PILOT USER: EXPOSED
# 2. Fix it
.\scripts\deploy.ps1 -WhatIf
.\scripts\deploy.ps1
.\scripts\verify.ps1
.\scripts\replay.ps1                # pilot user again: not exposed
# 3. Only now, licences
.\scripts\assign-licences.ps1
# 4. Break it (break-it.md), put it back, clean up
.\scripts\teardown.ps1
.\scripts\teardown.ps1 -Groups
```

`replay.ps1` is **not Copilot**. It asks two questions as an ordinary employee: can I open the file, and does Microsoft Search find it?
Copilot uses the same permissions, so a "yes" means Copilot could use the file.

**Roles:** SharePoint Administrator for the site scripts. Graph scopes are at the top of each script that uses Graph. The pilot user's
sign-in needs an admin's consent for `Files.Read.All` and `Sites.Read.All`.

**Offline tests:** `.\tests\offline.ps1`

## Limits

- `find-oversharing.ps1` sees site-level entries on sites you administer. It doesn't look at single files or sharing links.
- The two claim strings in the scripts (everyone, and a security group) still have to be confirmed live.
- Search takes time to index a new file. Permissions take effect first.
