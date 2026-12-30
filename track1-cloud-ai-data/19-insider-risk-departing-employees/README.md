# T1·19 · Detecting Data Theft by Departing Employees with Purview Insider Risk Management

**HR says who is leaving, Insider Risk watches what they take, Adaptive Protection tightens their limits, and eDiscovery keeps the evidence.**
Track 1 · data security. The video: *Detecting Data Theft by Departing Employees with Purview Insider Risk Management* on SecureTechWithJKA.

- [Click-through guide](guide/click-through.md)
- [Break it](break-it.md)

**Status: live run in progress.** On 2026-12-30 Steps 1 to 5 and the audit retention policy were built in a dev tenant. The break-it is under way: HR's file went in with one
leaver missing, `verify.ps1` caught it (15 PASS, 1 FAIL), and both test users downloaded the 40 files. The audit search hasn't confirmed those downloads yet. The alert,
the restore, the eDiscovery case and the risky AI policy haven't run live. The offline test runs the real scripts against a pretend tenant in
memory (`evidence/offline-tests.txt`). It proves the scripts' own logic. It doesn't prove that Microsoft's services accept every call.

**Still to do:** the rest of the live run, screenshots, the architecture pack, the script and the teleprompter.

> **COST / LICENCE**
> - **Microsoft 365 E5**, the Purview Suite, or a trial. One seat for each of the two test users.
>   **Office 365 E5 isn't enough**, even with EMS E5: it doesn't include Insider Risk Management. Run `scripts/check-licence.ps1` first.
> - **Left off because they add a bill:** the built-in Google Drive, Box and Dropbox indicators need pay-as-you-go billing.
> - **Optional:** forensic evidence, and the browser signal for copies to a personal cloud drive, need an onboarded Windows laptop.
> - No Azure resources.
> - **Dev or trial tenant only.** Insider Risk settings and Adaptive Protection apply tenant-wide.

> **PRIVACY**
> This tool watches people at work. Before you use it for real, talk to HR, legal and, where you have one, the works council. Purview hides names
> by default, and different role groups see different things. The mask has gaps: names still show inside file and activity details, and in exported alerts.
> An alert is a reason to look. It isn't proof that somebody did wrong.

## The problem

A senior chemist at Brackenfold Pharma (fictional) hands in their notice. Over the next two weeks, 9,000 files go to a personal cloud drive.
Every download was allowed, because the files were part of the job.

So: **how do we notice in time, without treating everyone who resigns as a thief?**

(The company, the chemist and the 9,000 are made up. The lab uses 40 small text files.)

## What hands off to what

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Role groups and audit | Decides who may look, and makes sure there's something to look at | A log to read |
| 2 | HR connector | Tells Purview who is leaving, and when | The trigger |
| 3 | Insider Risk settings | Hides names, picks the signals, looks back 90 days | Signals to score |
| 4 | Policy: data theft by departing users | Scores what a leaver does around their notice | An alert |
| 5 | Adaptive Protection | Turns the score into a level that DLP and Conditional Access can read | Tighter limits for one person |
| 6 | Audit retention and search | Keeps the records the one-year default misses, and counts what left | Facts |
| 7 | Alert, case, notice, Defender XDR | A person reads it and decides | A reason to open a case |
| 8 | eDiscovery | Holds the mailbox, OneDrive and site, then searches | Evidence that can't be deleted |
| 9 | Risky AI usage policy | Notices sensitive data in Copilot prompts and answers | More signals for the same score |

## Two ways to build it

- **Code** (`scripts/`): Steps 1, 5, 6 and 8, plus the app and upload for Step 2.
- **Portal** (`guide/click-through.md`): all 9 steps.

**Portal only, as of 2026-12-30:** we found no documented cmdlet or API for Insider Risk policies and settings, forensic evidence, notice templates,
Adaptive Protection levels, or creating the HR connector. `verify.ps1` prints **MANUAL** for those and says where to look.

## Run it

```powershell
# 1. Create scripts/config.local.psd1 (git-ignored): TenantId, UpnSuffix, OperatorUpn, SharePointName
.\scripts\plant-before.ps1 -WhatIf
.\scripts\plant-before.ps1
# 2. Preview, build
.\scripts\deploy.ps1 -WhatIf
.\scripts\deploy.ps1
# 3. Guide steps 2 to 5 in the portal. Put the connector's job ID in config.local.psd1
# 4. Do the break-it now (break-it.md), then the good upload
.\scripts\upload-hr.ps1
.\scripts\verify.ps1
# 5. What did they take? Then, once you've read the alert, open the case
.\scripts\search-audit.ps1 -Alias t119.chemist
.\scripts\open-case.ps1
# 6. Clean up
.\scripts\teardown.ps1
```

Safe by default: DLP is in simulation. Conditional Access is report-only and covers only the lab's two leavers. `-Enforce` turns both on.

## How long things take (Microsoft's figures)

| What | Allow |
|---|---|
| Role group changes | up to 30 minutes |
| Adaptive Protection, after you turn it on | up to 36 hours |
| An eDiscovery hold | up to 24 hours |
| First analytics scan | up to 48 hours |

## Permissions

- Each script lists its Graph scopes at the top and asks only for those.
- **Roles:** Compliance Administrator and Conditional Access Administrator, or Global Administrator of the dev tenant. The connector needs
  **Data Connector Admin**.
- The lab puts you in the full **Insider Risk Management** group so one person can do every step. **At work, split it:** Admins build the policy and
  can't open alerts. Analysts and Investigators open alerts and can't change the policy.
- `upload-hr.ps1` makes a one-hour secret, uses it once and deletes it.
