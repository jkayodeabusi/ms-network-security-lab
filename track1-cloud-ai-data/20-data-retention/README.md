# T1·20 · Managing Data Retention and Deletion with Microsoft Purview Data Lifecycle Management

**Adaptive scopes, retention policies, retention labels, auto-labelling, disposition review, policy lookup, recovery and
Microsoft 365 Backup, built as one solution.** Track 1.

- [Click-through guide ](guide/click-through.md)
- [Break it](break-it.md)

**Status: partly run live on 2026-12-30, in a dev tenant.** Everything is built. The three seven-year policies are on for the pilot,
the old one-year policy is off, and auto-labelling is in simulation. `verify.ps1`: 11 PASS, 0 FAIL, 4 WARN, 5 MANUAL. The break-it gives exactly 1 FAIL and restores to 0.
Output: [checks](evidence/live-verify.txt), [break-it](evidence/live-break-it.txt).

| Not done yet | Why |
|---|---|
| Scope members | the scope is new and still filling (up to 5 days) |
| Simulation results | they take one or two days |
| Recovering a deleted item | the policies were switched on on 2026-12-30 and can take up to 7 days to apply |
| The last screenshots (scope members, simulation, recovery) | they need the waits above |
| Architecture pack, script | after the live run |
| Microsoft 365 Backup | pay-as-you-go, so it needs its own OK |

**Seen live, module 3.11.1 on PowerShell 5.1**

- `New-AdaptiveScope -FilterConditions` failed with a single condition, written as a list or as Microsoft's own example. The lab uses `-RawQuery`.
- With `-RawQuery` it returned a cast error, but the scope was there afterwards.
- `Get-AdaptiveScopeMembers` gives a server error on a brand-new scope. The checks show that as a warning, never a pass.
- `Get-AppRetentionCompliancePolicy` leaves out who a policy covers unless you add `-DistributionDetail`.
- A failed cmdlet doesn't stop a script by itself. `common.ps1` makes it stop.

The offline tests swap the Purview cmdlets for a small stand-in. They prove the scripts' own logic, including Microsoft's worked
examples of which setting wins. They don't prove how Microsoft 365 behaves.

> **COST / LICENCE**
> - Run in a **dev or trial tenant**, with one test mailbox and one test site.
> - **Adaptive scopes, auto-labelling and disposition review** need Microsoft 365 E5, or E3 plus the Purview Suite.
>   Basic retention policies and hand-applied labels work with E3.
> - **Copilot retention** also needs a Microsoft 365 Copilot licence for the user, going by Microsoft's service description.
> - **Microsoft 365 Backup:** $0.15 per GB per month of protected content (list price, checked 2026-12-30). Restores are free.
>   Backups you already have keep costing money after you remove a policy, until they expire or you offboard.

## The problem

Wexcombe Wealth (fictional) manages other people's money. It must keep client messages for **seven years**, and delete
marketing drafts after **one**. A regulator asks for Teams chats from 2021. Half are gone. An old policy has been deleting them
after a year, and nobody remembered it was there.

So: **what must we keep, what must go, and which setting wins when two disagree?**

## What hands off to what

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Adaptive scope | Finds the client advisers by department, every day | A list that keeps itself up to date |
| 2 | Retention policies | Keep client chats and email for seven years, then delete them | A floor nobody can fall through |
| 3 | Retention labels | One file, one rule: client record or marketing draft | A setting that travels with the file |
| 4 | Auto-apply | Puts the label on by keyword or by bank account number | Labels nobody has to remember |
| 5 | Copilot policy | Keeps prompts and responses like any other client message | AI chats a regulator can ask for |
| 6 | Policy lookup, plus `precedence.ps1` | Shows every policy on one person, and which one wins | An answer before the regulator asks |
| 7 | Recovery | Finds what was deleted but is still kept | The file, back |
| 8 | Microsoft 365 Backup | Puts a whole site back quickly after a mass deletion | Business as usual |

## Build it

1. Copy these keys from `scripts/config.psd1` into `scripts/config.local.psd1` (git-ignored) and fill them in: `TenantId`,
   `OperatorUpn`, `PilotMailbox`, `PilotSite`, `ReviewerUpn`, `LicenceSkus`.
2. In its own PowerShell window, make the test adviser and the test site: `.\scripts\make-pilot.ps1`.
   Or use your own, with the department `Client Advice` in Entra.
3. In a new window, run:

```powershell
.\scripts\plant-before.ps1
.\scripts\find-policies.ps1
.\scripts\deploy.ps1 -WhatIf
.\scripts\deploy.ps1
.\scripts\verify.ps1
.\scripts\precedence.ps1
```

**What's safe by default**

- Retention policies have no simulation mode, so they're created **switched off**. `-Enforce` switches them on, for the pilot only.
- Auto-label policies run in **simulation**. The scripts never take them out of it.
- `-WhatIf` is handled by the scripts themselves, because Microsoft says the switch does nothing in this PowerShell.
- The scripts refuse `All` as a location, and never use Preservation Lock. A locked policy can't be switched off or removed, even by you.

**Leave time:** a scope can take five days to fill, and policies and labels up to seven days to apply.

## Clean up

```powershell
.\scripts\teardown.ps1 -WhatIf
.\scripts\teardown.ps1
```

It removes only the lab's own objects. If something is "still in use", wait and run it again.
