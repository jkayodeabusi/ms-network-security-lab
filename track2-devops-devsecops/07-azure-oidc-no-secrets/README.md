# T2·07 · Deploying to Azure from GitHub Actions Without Secrets Using OIDC

**The video:** Track 2 · Block B · GH-200 (secure and optimise), AZ-401 (security and compliance).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/07-azure-oidc-no-secrets/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-environment-scoped-managed-identity.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - GitHub: a **Free** org with **public** repos. On Free, Pro and Team, reviewers and wait timers don't work on private repos.
> - Azure: one container app that scales to zero and two standard Key Vaults. Expect cents, not dollars. **Run `teardown.ps1` when you're done.**
> - The break-it uses **flexible federated credentials, a preview**.

> ⚠️ **Test organization and test subscription only.** The repos are public, so their run logs are public too: the lab prints
> only a harmless marker. During the break-it, any repo in your org can deploy to the lab's resource group. Restore it right after.

## The story

At Fernmoor Insurance (fictional), Tomasz debugged a failing deploy by printing a secret with a space between every letter, so
GitHub couldn't hide it. A contractor's pull request from a fork ran the same step, because the private repo had **Send secrets
to workflows from pull requests** ticked. The production client secret was in the log, valid for another fourteen months.
Fernmoor had thirty like it. One of them deploys the claims assistant, an AI app.

## Five moves, five answers

| Red's move | Blue's answer | Who says no | The one setting |
|---|---|---|---|
| 1 · Use the stolen secret | **Managed identity**, no password | nobody: there's nothing to use | three identifiers, no credential |
| 2 · Any workflow in the repo | **Federated credential** | Entra | the subject names the environment |
| 3 · The real workflow, from a branch | **Environment** rules | GitHub | deployment branches: `main` only |
| 4 · Another repo, same environment name | **Federated credential** | Entra | the subject names one repo, by ID |
| 5 · Print the value | **Key Vault reference** | nobody: the pipeline never had it | the app's identity reads its own vault |

## Prerequisites

1. A **test GitHub organization** you own, and **GitHub CLI**: `gh auth login --scopes "repo,workflow"`
2. **Azure CLI**, signed in to a **test subscription** where you're Owner (the lab creates role assignments).
3. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>'; SubscriptionId = '<your-test-subscription-id>' }`

## Run it (in this order)

```powershell
node tests/trust-model.mjs            # no sign-in: which runs would both locks allow?
./scripts/deploy.ps1 -WhatIf          # changes nothing
./scripts/deploy.ps1                  # Steps 1 to 5: repos and gate, then Azure, then the IDs
# guide G1 in the browser: untick admin bypass
./scripts/run-moves.ps1               # Steps 5 to 7: one deploy and four attacks. You approve two runs
./scripts/break-it.ps1 -Phase Open    # Step 8: the wildcard. Asks first
./scripts/break-it.ps1 -Phase Restore # do this right after
./scripts/verify.ps1                  # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                # deletes the resource group, purges the vaults, reads back. The repos are free and stay
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Repos and the gated environment | `scripts/deploy.ps1` | [G1](guide/click-through.md#g1) |
| 2 | Deploy identity and the federated credential | `bicep/modules/identity.bicep` | [G2](guide/click-through.md#g2) |
| 3 | Two vaults, one per reader | `bicep/modules/vaults.bicep` | [G3](guide/click-through.md#g3) |
| 4 | The app reads its own config | `bicep/modules/app.bicep` | [G4](guide/click-through.md#g4) |
| 5 | The deploy, with an approval | `repos/fernmoor-claims-assistant/.github/workflows/deploy.yml` | [G5](guide/click-through.md#g5) |
| 6 | Moves 2, 3 and 4 | `scripts/run-moves.ps1` | [G6](guide/click-through.md#g6) |
| 7 | Move 5: what masking misses | `…/leak-demo.yml` | [G7](guide/click-through.md#g7) |
| 8 | Break it: trust the whole org | `scripts/break-it.ps1`, `bicep/break-it.bicep` | [break-it.md](break-it.md) |

## Known limits (said honestly)

- **The app is a sample image** standing in for the T1·15 AI app. Its AI endpoint is a placeholder address in Key Vault.
- **Whoever can deploy the app can read what the app reads.** Container Apps Contributor can also list the app's secrets
  (facts K7). The approval is what protects that.
- **`tests/trust-model.mjs` is a model** of the documented rules. The real refusals come from `run-moves.ps1`.
- **Self-review is allowed in the lab**, because one person couldn't approve their own run otherwise. Set `PreventSelfReview = $true` at work.
- The vaults have no purge protection, so the lab can remove them. Turn it on for anything real (FF03).
- `azure-pipelines/deploy.yml` shows the same design in Azure Pipelines. It hasn't been run.

## Tested

Offline on 2026-12-24: Bicep compiles, PowerShell, YAML and JSON parsed, actionlint clean, trust model 10 of 10
([evidence](evidence/README.md)).

Live on 2026-12-24, in a test GitHub org and a test subscription: the deploy went out with no stored credential, moves 2, 3 and 4 were
refused, the wildcard let the other repo in on the first try, and removing it shut it out again. `verify.ps1`: all checks PASS. Both federated
changes worked within seconds for us; Microsoft says to allow a few minutes. The Azure side was then deleted and read back.
