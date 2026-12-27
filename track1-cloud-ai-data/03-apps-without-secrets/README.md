# T1·03 · Securing Azure Workload Identities with Managed Identities and Federated Credentials

**Managed identities, federated credentials, user consent, admin consent, grant review and app governance, built as one
solution.** Track 1 · Block A · Identity and access. The video: *Securing Azure Workload Identities with Managed
Identities and Federated Credentials* on SecureTechWithJKA.

- [Architecture diagram (Mermaid) and trust boundaries](architecture/diagram.md)
- [Solution report](architecture/solution-report.md) · interactive version: `architecture/solution-report.html`
- [ADR-001](architecture/adr-001-identity-instead-of-secret.md)
- [Threat notes](architecture/threat-notes.md)
- [Click-through guide](guide/click-through.md)
- [Break it](break-it.md)

**Status: run live on 2026-12-25, app governance and teardown on 2026-12-27** ([read-back](evidence/live/teardown.txt)), in a dev tenant and a test subscription: 10 FAIL before, 17 PASS and 0 FAIL after, and
one FAIL when we broke it on purpose. The output is in [evidence/live](evidence/live/), the screenshots in the guide.

> **COST / LICENCE**
> - Run in a **dev or trial tenant** and a **test subscription**. Steps 3 and 4 change the whole tenant.
> - **Steps 1 to 7 need no paid Entra licence.**
> - **Step 8, Conditional Access for the app:** Microsoft Entra **Workload ID Premium**, sold per workload identity. Off
>   by default.
> - **Step 9, app governance:** Microsoft Defender for Cloud Apps.
> - **Azure:** an empty storage account, and a small container that runs for a minute or two. Expect cents. Run
>   `teardown.ps1` when you're done.

## The problem

Wrenfield Payroll (fictional) runs payroll for other companies. Thirty of its people clicked **Accept** on an "AI email
assistant". It asked to read their mail and to stay signed in. They reset passwords. The app kept reading.

While they looked for it, they found a second problem. Their own integrations sign in with client secrets, pasted into
config files.

Both are the same question: **which apps can sign in here, and what proves it's them?**

## What hands off to what

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Grant review script | Lists every app, what it can do, who said yes | A name to cut off |
| 2 | Revoke script | Switches the app off, removes consent, signs users out | A clean tenant to protect |
| 3 | User consent settings | Users can only say yes to basic sign-in | Everything else goes to Step 4 |
| 4 | Admin consent workflow | People ask, a reviewer answers | A short list of approved apps |
| 5 | Managed identity | Azure holds the credential; nobody can copy it | A token the app can trust |
| 6 | Federated credential | The app accepts that token instead of a secret | A secret nobody needs, so it's deleted |
| 7 | App management policy | Entra refuses new secrets on the app | The habit can't come back |
| 8 | Conditional Access for workload identities | The app only works from known addresses (optional) | A sign-in log worth reading |
| 9 | App governance | Watches what apps do after they're approved | Alerts for the weekly review |

## Two ways to build it

- **Code:** `scripts/` (Graph PowerShell) and `bicep/` (Graph Bicep + Azure Bicep).
- **Portal:** `guide/click-through.md`, same 9 steps.

## Run it

```powershell
# 1. Create scripts/config.local.psd1 (git-ignored): TenantId, UpnSuffix, OperatorUpn, SubscriptionId
az login --tenant <your dev tenant id>
# 2. The "before" state, then find the problem and cut it off
.\scripts\plant-before.ps1
.\scripts\review-grants.ps1 -LabOnly
.\scripts\revoke-app.ps1
# 3. Preview, build, check
.\scripts\deploy.ps1 -WhatIf
.\scripts\deploy.ps1
.\scripts\verify.ps1 -TrySecret
# 4. Break it (break-it.md), put it back, clean up
.\scripts\teardown.ps1
```

`deploy.ps1` deletes the old client secret only after the new sign-in has worked.

## About the "attack"

The AI Mail Assistant is **simulated**. It's an app registration with no code, no server and no credential, so it can't
read anything. `plant-before.ps1` writes the same record that Entra stores when a user clicks Accept.

## Permissions

- **Graph scopes** (asked for at sign-in, listed in `scripts/common.ps1`): Policy.Read.All, Policy.ReadWrite.Authorization,
  Policy.ReadWrite.PermissionGrant, Policy.ReadWrite.ConsentRequest, Policy.ReadWrite.ApplicationConfiguration,
  Policy.ReadWrite.ConditionalAccess, Application.ReadWrite.All, AppRoleAssignment.ReadWrite.All,
  DelegatedPermissionGrant.ReadWrite.All, User.ReadWrite.All, User.RevokeSessions.All, Directory.Read.All.
  `review-grants.ps1` and `verify.ps1` use read-only scopes (`verify.ps1 -TrySecret` needs the write set).
- **Roles:** Global Administrator of the dev tenant, Owner of the test subscription.

## Portal-only steps (said honestly)

App governance (Step 9) has no supported cmdlet that we found on 2026-12-25. It scored our simulated app 36 and flagged the unused
`Mail.Read`, but more than two days after we cut the app off, it still showed it as enabled, with 3 consents. Use it to find, and Entra to prove. The other way round, removing what users
agreed to (Step 2) is **code only**: the portal can't do it.
