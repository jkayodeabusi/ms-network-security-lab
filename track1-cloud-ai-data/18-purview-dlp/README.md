# T1·18 · Preventing Data Leaks with Microsoft Purview DLP Across Microsoft 365 and Endpoints

**DLP for mail, files, chat, laptops and Copilot, with an encrypted way to send what partners really need.** Track 1 · data security.
The video: *Preventing Data Leaks with Microsoft Purview DLP Across Microsoft 365 and Endpoints* on SecureTechWithJKA.

- [Click-through guide](guide/click-through.md)
- [Break it](break-it.md)
- [Architecture diagram (Mermaid) and trust boundaries](architecture/diagram.md)
- [Solution report](architecture/solution-report.md) · interactive version: `architecture/solution-report.html`
- [ADR-001](architecture/adr-001-tiered-blocks-and-one-pattern.md)
- [Threat notes](architecture/threat-notes.md)

**Status: partly run live (2026-12-30), in simulation. Nothing was blocked.** Output: `evidence/live/`.

| Step | Live result |
|---|---|
| 1 to 3 · information type, mail, files and chat | built, read back, in simulation |
| 4 · laptops | policy built, in simulation: paste, upload, USB and print. The AI website group had to be added in the portal once. **No laptop onboarded, so no paste has been tested** |
| 5 · Cloud Apps | not looked at yet |
| 6 · partner mail | **not built**: the service refuses the branded template (below) |
| 7 · Copilot prompts | built, read back, in simulation |

No test mail, file, paste or prompt has been sent through the policies yet. The break-it hasn't run live.

> **COST / LICENCE**
> - **Microsoft 365 E5**, the Purview Suite, or a trial. Microsoft's licence page lists **Endpoint DLP and DLP for Teams there, and not
>   under Office 365 E5**. Advanced Message Encryption is in both.
> - The Copilot policy does something visible only if the pilot user has Copilot or Copilot Chat.
> - No Azure resources. A test laptop is needed for Step 4. If you use a virtual machine, that has its own cost.
> - **Dev or trial tenant only.** DLP applies tenant-wide and can take up to 24 h.

## The problem

Brackenfold Pharma (fictional) works with research partners. People have to share. But formulations keep leaving by mail and by link, and
last week somebody pasted one into a public AI chatbot to ask why a coating had cracked.

So: **how do we stop the leak without stopping the work?**

## What hands off to what

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Sensitive information type | Knows what a formulation code looks like | A name every rule can use |
| 2 | DLP for Exchange, SharePoint, OneDrive, Teams | Watches mail, files and chat | A match |
| 3 | Rule order and override | One code: say why. A whole recipe book: no | A decision, and a reason on record |
| 4 | Endpoint DLP | Stops paste and upload to AI websites; holds back USB and print | An alert from the laptop |
| 4 | Just-in-time protection | Holds a file back until it has been checked | No gap for new files |
| 5 | Defender for Cloud Apps | Old file policies move to Purview before they're retired | One place for DLP |
| 6 | Message Encryption | Partner mail goes out encrypted, and closes after 7 days | The safe way to say yes |
| 7 | DLP for Copilot | No answer to a prompt with a formulation in it | The same rule for our own AI |

## Run it

```powershell
# 1. Create scripts/config.local.psd1 (git-ignored): TenantDomain, OperatorUpn, PilotUser, PartnerDomain
.\scripts\deploy.ps1 -WhatIf
.\scripts\deploy.ps1            # simulation: nothing is blocked
.\scripts\verify.ps1
# 2. Read the simulation results. Then, and only then:
.\scripts\deploy.ps1 -Enforce
.\scripts\verify.ps1 -Enforced
# 3. Break it (break-it.md), put it back, clean up
.\scripts\teardown.ps1
```

With `-Enforce`, the device and Copilot policies apply to the pilot user only. The mail, files and chat policy covers everyone, but it only
looks for the lab's made-up code.

**Roles:** Compliance Administrator and Exchange Administrator. **Offline tests:** `.\tests\offline.ps1`.

## Portal only (said honestly)

- The website groups, unallowed browsers and just-in-time protection. `Set-PolicyConfig` has a `SiteGroups` parameter, but Microsoft's page
  doesn't describe it (2026-12-29).
- Onboarding the laptop with Intune. We chose the portal, where the package comes from the connector by itself.
- Step 5, the migration wizard. On 2026-12-30 the Purview portal said the move is "temporarily unavailable" (MC1449180).

## What we found out by running it

- **`GenerateAlert SiteAdmin` is refused.** The cmdlet's page lists it. The service wants an email address, so the scripts use the admin's.
- **The device settings were hidden from a Global Administrator.** `EndpointDlpLocation` and `EndpointDlpRestrictions` weren't there at all.
  Microsoft's page asks for the Compliance Administrator or Compliance Data Administrator role. Our tenant also has Office 365 E5, not
  Microsoft 365 E5. We added the role: still hidden minutes later. We then started a Purview Suite trial and assigned one licence, and the
  settings appeared. By then the role was over an hour old, so we can't say for certain which one did it.
- **The branded mail template is refused, and we don't know why yet.** The only message is "a server side error". We ran
  `Enable-OrganizationCustomization`, and `IsDehydrated` went from `True` to `False`. Minutes later, a template with nothing but a name was
  still refused. `Test-IRMConfiguration` passes, so plain encryption works. It may need time, and we'll try again.
- **Rule updates were still refused more than an hour after the policies were made**, while they showed `Pending`. Editing the devices
  rule in the portal worked in that state. Running `deploy.ps1` again on that rule hung
  for minutes instead. We stopped it, and the rule was intact.
- **The ready-made *Generative AI Websites* group didn't come back from `Get-PolicyConfig`**, even with the licence. The portal does list it, under
  Settings > Data Loss Prevention > Endpoint DLP settings. We found no published ID for it. We added it to the rule in the portal, and
  then PowerShell showed its ID on the rule. `deploy.ps1` now reuses it from there.
- **Microsoft's default Copilot policy was already there, in simulation**, as its page says.

## Still open

- `PasteToBrowser` and `CloudEgress` come from a Microsoft blog post, not from the cmdlet's own page. The portal saves them in the same shape.
- Whether the ID of *Generative AI Websites* is the same in every tenant.
- Whether the partner mail rule and the DLP override work together on the same message.
- Whether blocking prompts has reached the tenant. Microsoft's page calls it preview.
