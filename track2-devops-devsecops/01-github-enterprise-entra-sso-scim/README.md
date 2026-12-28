# T2·01 · Setting Up a Secure GitHub Enterprise with Entra ID SSO and SCIM

**The video:** Track 2 · Block A · GH-100 (identities and access, enterprise administration).

**New here? Start with the story:** [play it in your browser](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/01-github-enterprise-entra-sso-scim/in-plain-english.html) or [read it in plain English](in-plain-english.md)

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/01-github-enterprise-entra-sso-scim/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-managed-users-oidc.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - Steps 1, 4 and 9 (audit, baseline, leaver audit) run on **any GitHub organization**, Free included.
> - Steps 3, 5, 6, 7 and 8 need **GitHub Enterprise Cloud** (a trial works) with **Enterprise Managed Users**, which you
>   choose when you create the enterprise. Step 3 also needs an Entra tenant where you can consent as Global Administrator.
> - Step 7 needs Copilot Business or Enterprise licences to have any effect.
> - `bicep/` creates an **Event Hubs Standard namespace, billed by the hour** until you delete the resource group.

> ⚠️ **Test organization only.** `apply-baseline.ps1` changes **org-wide** member privileges. It saves a snapshot first and
> `teardown.ps1` puts it back. The scripts refuse an org whose name doesn't contain `test`.

## The story

Larkfield Bank (fictional) is moving 600 developers from a self-hosted Git server to GitHub. During the pilot, a
developer called Tomas left in March. In August he was **still a member** of a GitHub org: a team lead had added his
personal account by hand, and it had forked an internal repo. Entra had been right the whole time. GitHub never asked it.

The video follows one developer's life at the bank, and the control behind each moment.

## What each control does here

| Moment | Control | Stops | The one setting |
|---|---|---|---|
| Before day one | **Enterprise Managed Users** | personal accounts holding company access | enterprise type, chosen at creation |
| Day one | **Entra ID OIDC** single sign-on | a stolen token used from another network | Conditional Access IP conditions |
| Day one / last day | **SCIM provisioning** | leavers who keep access | assigned users and groups only |
| Week one | **Teams linked to Entra groups** | access granted by hand | IdP group on the team |
| Week one | **Enterprise member policies** | forks and private corners | base permission none; forking off |
| Month six | **Copilot enterprise policies** [AI workload] | one org enabling AI features for everyone | decide at the enterprise, don't delegate |
| All year | **Audit log streaming** to Event Hubs | finding out by accident | a send-only key |
| The bad day | **Setup user + recovery codes** | lock-out when Entra is down | codes offline, tested |

## Prerequisites

1. A **test GitHub organization** you own, named with `test` in it. **GitHub CLI** signed in:

   ```powershell
   gh auth login --scopes "repo,admin:org"
   ```
2. **PowerShell 5.1 or 7.** For Step 3's check: `Microsoft.Graph.Authentication`. For Step 6: Azure CLI with Bicep.
3. For the enterprise steps: a GitHub Enterprise Cloud trial with managed users. Follow the [guide](guide/click-through.md).

Your org name goes in `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>' }`.

## Run it (in this order)

```powershell
./tests/run-offline.ps1                      # Step 9's logic on sample data: no network, no sign-in
./scripts/audit-org.ps1                      # Step 1, read-only
./scripts/apply-baseline.ps1 -WhatIf         # Step 4: lists each change
./scripts/apply-baseline.ps1                 # Step 4: snapshot, change, read back
./scripts/entra-provisioning-status.ps1      # Step 3, read-only, only after guide G3
az deployment group create -g <rg> -f bicep/main.bicep    # Step 6, optional, bills by the hour
./scripts/prove-stream-key.ps1 -ResourceGroup <rg>        # Step 6: what a leaked stream key can do
./scripts/leaver-audit.ps1                   # Step 9, read-only: needs state/roster.csv (guide G9)
./scripts/verify.ps1                         # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                       # settings back from the snapshot
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Audit: members, owners, privileges, credentials | `scripts/audit-org.ps1` | [G1](guide/click-through.md#g1) |
| 2 | Choose the enterprise type | [ADR-001](architecture/adr-001-managed-users-oidc.md) | [G2](guide/click-through.md#g2) |
| 3 | OIDC sign-in and SCIM with Entra | `scripts/entra-provisioning-status.ps1` (read-back) | [G3](guide/click-through.md#g3) |
| 4 | Member privileges baseline | `scripts/apply-baseline.ps1` | [G4](guide/click-through.md#g4) |
| 5 | Teams from Entra groups, custom repository role | portal only | [G5](guide/click-through.md#g5) |
| 6 | Audit log streaming | `bicep/main.bicep`, `scripts/prove-stream-key.ps1` | [G6](guide/click-through.md#g6) |
| 7 | Copilot enterprise policies | portal only | [G7](guide/click-through.md#g7) |
| 8 | Break-glass: setup user and recovery codes | portal only | [G8](guide/click-through.md#g8) |
| 9 | Break it: SAML without SCIM | `scripts/leaver-audit.ps1`, `tests/` | [break-it.md](break-it.md) |

## Known limits (said honestly)

- **The three-column comparison is a model.** The member lists in `tests/fixtures/cases.json` are what GitHub's docs say
  each set-up leaves behind (facts S2, S4, S5). They aren't output from a live enterprise until someone runs G3 and G9.
- **Not every baseline setting exists on every plan.** Internal repositories are Enterprise only. The script reads each
  setting back and reports the ones your plan ignores.
- **`leaver-audit.ps1` trusts your roster.** If the CSV is old, so is the answer.
- The setup user's SCIM token has **no expiry**, as GitHub's docs require (facts S6). Vault it; T2·03's token lifetime
  policy must exempt it.

## Tested

**Run live on 2026-12-24** ([evidence](evidence/README.md)): steps 1, 4 and 9 in a test GitHub organization on the Free plan, and step 6's
Bicep in an Azure test subscription (created in under two minutes, deleted the same hour). `verify.ps1`: 8 PASS, 1 INFO, 4 SKIP.

- **Internal repositories don't exist on the Free plan.** GitHub refuses that one setting, and the script says so and goes on.
- **The stream key:** adding an event worked (201). Reading the hub's settings didn't (401).
- **The leaver:** with a roster that says the only member has left, the audit finds them.

**Not run: steps 2, 3, 5, 7, 8 and GitHub's side of step 6.** They need a GitHub Enterprise Cloud trial with managed users.
Offline too: every file parsed, and `tests/run-offline.ps1` 5 of 5.
