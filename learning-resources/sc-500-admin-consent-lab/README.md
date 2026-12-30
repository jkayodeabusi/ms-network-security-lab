# SC-500 lab: admin consent for a delegated Graph app

## Purpose
Answer one exam scenario from hands-on experience instead of memory. A tenant has user consent disabled. A single-tenant web app, ReportsPortal, uses delegated Microsoft Graph permissions. Employees must sign in with no consent prompt, and the app must act on behalf of each signed-in user. Which configuration works?

Answer: **grant tenant-wide admin consent** for the delegated permissions. A managed identity does not fit, because it authenticates an Azure resource and has no signed-in user. Application permissions do not fit either, because the app would act as itself and not as the employee.

## What you do
1. Disable user consent in your own tenant (lab tenant only).
2. Register ReportsPortal as a single-tenant app.
3. Add delegated `User.Read` and `Calendars.Read`.
4. Sign in as a regular user and see the "Need admin approval" block.
5. Grant admin consent.
6. Repeat the sign-in with no prompt, get a token for ReportsPortal, and read its claims.
7. Test the wrong answers, then clean up.

Guide: [admin-consent-lab-guide.html](admin-consent-lab-guide.html). Once GitHub Pages serves it: https://jkayodeabusi.github.io/ms-network-security-lab/learning-resources/sc-500-admin-consent-lab/admin-consent-lab-guide.html

## Result
**Not yet run end to end, so no results are claimed.** Unlike the numbered labs, this one has no verify scripts and no PASS/FAIL evidence. What the guide expects, based on Microsoft Learn:
- Before consent: "Need admin approval" (AADSTS90094) for a non-admin user.
- After consent: no prompt. The token carries `scp` (delegated scopes), plus `oid` and `upn` for the user. An app-only token would carry `roles` and no user.

Update this section with screenshots and dates once the lab has been run.

## Lessons learned
- Test with your own app's client ID. Graph Explorer is a different app with its own consent, so it cannot show whether ReportsPortal is consented. The first draft of this lab made that mistake.
- Error codes differ by situation. AADSTS90094 is the policy block with user consent off. AADSTS65001 is the plain "not consented" error.
- Admin consent applies to everyone in the tenant. User consent applies to one user.
- Delegated means a user is present in the token. App-only means no user.
- Admin consent only works if the permissions are already listed on the app registration.

## Safety
Use a lab tenant. The secret created in the guide is short-lived and is removed when the app is deleted in cleanup. Never commit tokens, secrets or tenant IDs. The repo `.gitignore` already blocks local config files.
