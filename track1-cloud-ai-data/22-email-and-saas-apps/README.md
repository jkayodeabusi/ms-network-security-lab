# T1·22 · Protecting Email and SaaS Apps with Defender for Office 365 and Defender for Cloud Apps

**Preset policies, CFO impersonation protection, Safe Links, Safe Attachments, automated investigation, attack simulation,
guest access, shadow AI discovery and session control, built as one solution.** Track 1 · Data security.

- [Click-through guide](guide/click-through.md)
- [Break it](break-it.md)

**Status: run live on 2026-12-30 and torn down the same day.** With everything on, `verify.ps1` gave
15 PASS, 0 FAIL, 1 WARN, 5 MANUAL ([output](evidence/live-16-whole-tenant-settings.txt)). The WARN is Conditional Access, which stayed
report-only.

A mail sent as the CFO from an outside address was quarantined by *T1-22 Protect the CFO*
([evidence](evidence/live-04-test-mail-cfo-caught.txt)).

With that protection off, the same mail was delivered to the other finance mailbox
([evidence](evidence/live-06-test-mail-payroll-landed.txt)). The protection was turned back on, and
`verify.ps1` confirmed it. A third mail was quarantined too, but by Microsoft's default filter, so it doesn't re-test the CFO policy.

The practice phish reached both finance test mailboxes
([evidence](evidence/live-11-practice-phish-delivered.txt)). Accounts Payable clicked and typed a password,
and Payroll reported it. Payroll also reported the fake CFO mail, which started an automatic investigation. It proposed two soft deletes,
which were approved by hand and completed ([evidence](evidence/live-15-soft-delete-approved.txt)). The first practice phish was in Swedish, so it was cancelled and
replaced ([first run](evidence/live-09-practice-phish-first-run.txt), [replacement](evidence/live-10-practice-phish-english.txt)).

The made-up traffic log gave a report with 20 apps, 11 of them generative AI ([evidence](evidence/live-18-cloud-discovery-ready.txt)).
Teams stopped accepting new chats from personal accounts ([evidence](evidence/live-17-teams-external-access.txt)).

Not done live:

- **Tagging an app** (Step 8). Tags apply to the whole tenant, so the guide shows the menu only.
- **The session policy** (Step 9). Defender refuses to create one while Conditional Access is report-only
  ([evidence](evidence/live-19-session-policy-refused.txt)).

**Torn down on 2026-12-30**, and the old tenant settings are back ([evidence](evidence/live-20-teardown.txt)).

The guide has its screenshots. The architecture pack is still to do.

> **COST / LICENCE**
> - Run in a **dev or trial tenant**. Mail policies reach only the lab's two groups. Three settings change the **whole tenant**,
>   and they need `-Enforce`.
> - **Microsoft 365 E5**, or Defender for Office 365 Plan 2 plus Defender for Cloud Apps plus Entra ID P1.
> - **Four free licence seats** for the test people. Some tenants hold E5 as two licences. Then set `LicenseSku` to
>   `ENTERPRISEPREMIUM` (Office 365 E5), which covers the mailbox and email protection. No Azure cost.

## The problem

Pennock & Vale (fictional) are accountants, and it's tax season. An email arrives in Accounts Payable. It sounds exactly like the
CFO, because an AI wrote it that way. It asks for one small thing: new bank details on an invoice. The name is right. The
address is not.

Meanwhile the staff use 140 cloud apps that nobody approved. Some are AI apps, and client files are going in.

So: **who is really writing to us, and where is our data going?**

## What hands off to what

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Standard preset security policy | Microsoft's recommended settings for the office staff | A baseline, so you only tune the risky desk |
| 2 | Anti-phishing policy | Watches for anyone pretending to be the CFO | A quarantined mail |
| 3 | Safe Links and Safe Attachments | Checks links at the click, and opens files in a sandbox first | A verdict |
| 4 | Automated investigation | Finds the same mail in other mailboxes, and suggests a clean-up | A decision for a person |
| 5 | Attack simulation training | A practice phish for the finance desk | The names of who needs help |
| 6 | Guest and external access | Ends "Anyone" links, and limits who can invite guests | Fewer open side doors |
| 7 | Cloud discovery | Lists the apps people really use, AI apps included | An app list with risk scores |
| 8 | Sanctioned and unsanctioned tags | Your decision on each app | Defender for Endpoint, which does the blocking |
| 9 | Session policy | Limits what an approved app allows in the browser | A log of what was stopped |

## Two traps this lab is built around

- **A preset beats a custom policy.** If the Standard preset covers the finance desk, your CFO policy never runs. So the preset
  covers the office staff, the custom policy covers the finance desk, and `verify.ps1` fails if they overlap.
- **The Unsanctioned tag blocks nothing by itself.** Something has to enforce it: Defender for Endpoint, a supported web gateway,
  or a block script on your firewall.

## Build it again from zero

You need a dev or trial tenant with the licences above, and an admin account (roles are listed at the top of `deploy.ps1`).
There's no Bicep, because nothing here is an Azure resource. The PowerShell scripts are the lab's infrastructure as code.

```powershell
# 1. Install the two modules, for your user only
Install-Module ExchangeOnlineManagement -MinimumVersion 3.7.0 -Scope CurrentUser
Install-Module Microsoft.Graph.Authentication -MinimumVersion 2.25.0 -Scope CurrentUser
# 2. Make your settings file, then fill it in
Copy-Item .\scripts\config.local.example.psd1 .\scripts\config.local.psd1
# 3. Look first, then build. New mailboxes can take several minutes
.\scripts\deploy.ps1 -WhatIf
.\scripts\deploy.ps1
# 4. Turn the Standard preset on in the portal, for the office staff group only (guide Step 1). Then check
.\scripts\verify.ps1
# 5. Send the practice phish, and make the sample traffic log for guide Step 7
.\scripts\deploy.ps1 -LaunchSimulation
.\scripts\make-sample-log.ps1
# 6. Whole-tenant settings (guide Step 6)
.\scripts\deploy.ps1 -Enforce
# 7. After the test mails (break-it.md), see where they went
.\scripts\check-mail.ps1
# 8. Clean up. First cancel the practice phish in the portal. If the read-back still lists items, run it again
.\scripts\teardown.ps1
```

**What the scripts can't do for you:**

| By hand | Where |
|---|---|
| Turn the Standard preset on the first time | Guide Step 1 |
| Send the fake CFO mails from an outside mailbox | [break-it.md](break-it.md) |
| Report a mail, then approve or reject the clean-up | Guide Step 4 |
| Open the practice phish as a test user (reset that user's password first) | Guide Step 5 |
| Teams external access | Guide Step 6 |
| Upload the traffic log and tag the apps | Guide Steps 7 and 8 |
| The session policy | Guide Step 9 |
| Cancel the practice phish if it's still running at teardown. The script tells you how | Defender portal |

Expect two sign-ins per run. The Graph and Exchange Online modules can't share one PowerShell process, so `mail-part.ps1` runs in its own.

`-Enforce` saves the old values first, and `teardown.ps1` puts them back. It never loosens a tenant that is already stricter.

## What isn't enforced, on purpose

- **Conditional Access is report-only**, so no browser session goes to Defender for Cloud Apps, and Defender won't let you create
  the session policy in Step 9. To see it work, turn the policy on for the test group only.
- **App blocking** needs a device in Defender for Endpoint. This lab tags apps and stops there.

## Test it offline

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\offline-mock.ps1
```
