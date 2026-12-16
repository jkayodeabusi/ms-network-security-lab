# Microsoft Security Labs: Cloud, AI and Data · DevOps and DevSecOps

These are the labs for the SecureTechWithJKA Microsoft series. Each episode solves one real business problem by wiring
Microsoft services together, and each lab builds that solution two ways:

- **Code:** Bicep for Azure (plus the Graph Bicep extension where it covers the Entra object), and Microsoft Graph
  PowerShell for the rest of Entra.
- **Portal:** a click-through guide in `guide/` that reaches the same end state.

Every lab has a `verify.ps1` that reads the tenant back and prints PASS / FAIL / WARN / MANUAL per step, a
`break-it.md` that replays one bad decision, and a `teardown.ps1`.

> ⚠️ **Run these in a dev or trial tenant and a test subscription, never production.** Some settings, such as PIM
> rules for Global Administrator and Conditional Access, apply to the whole tenant. Each lab's README has a
> COST / LICENCE banner. Conditional Access policies deploy in report-only unless you pass `-Enforce`.
>
> **Licence check:** *Office 365 E5* is not *Microsoft 365 E5*. Office 365 E5 has no Entra ID P1/P2 and no Intune, so
> Conditional Access, PIM and device compliance fail. Each `deploy.ps1` checks the tenant's licences first and stops
> with the missing plan names (AAD_PREMIUM, AAD_PREMIUM_P2, INTUNE_A).

> **Status:** T1·01 deployed to a dev tenant 2026-12-16 (report-only): `verify.ps1` all automated checks PASS. **T1·02 is
> dry-run only, not deployed yet.** Each episode's open questions are listed as CHECK items and settled on the first
> live run.

## Track 1 · Microsoft · Cloud, AI and Data Security

| Code | Lab | Needs |
|---|---|---|
| T1·01 | [Phishing-resistant sign-in](track1-cloud-ai-data/01-phishing-resistant-sign-in/) | Entra ID P1/P2, Intune |
| T1·02 | [Admin rights that expire: PIM in Entra and Azure](track1-cloud-ai-data/02-admin-rights-that-expire/) | Entra ID P2 or ID Governance, Defender CSPM |

## Track 2 · Microsoft · DevOps and DevSecOps Security

Coming as the episodes are built.

## Your tenant values stay on your machine

Each lab reads `scripts/config.psd1` (placeholders, committed) and then `scripts/config.local.psd1` (your values,
**git-ignored**). Create the local file next to `config.psd1`:

```powershell
@{
    TenantId       = '<your dev tenant ID>'
    UpnSuffix      = '<yourtenant>.onmicrosoft.com'
    OperatorUpn    = '<the admin account you sign in with>'
    SubscriptionId = '<your test subscription ID>'
    BreakGlassUpns = @('<bg-01@...>', '<bg-02@...>')   # EXISTING emergency-access accounts
}
```

The scripts stop if you're signed in to a different tenant or as a different account, and they refuse to run until
at least one break-glass account is listed. Run-time snapshots go to `state/`, which is also git-ignored.

## Tools

Microsoft Graph PowerShell (`Microsoft.Graph.Authentication`), Azure CLI and Bicep CLI. Versions are pinned in each
lab's `scripts/requirements.psd1`.

## Licence

[MIT](LICENSE).
