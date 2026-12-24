# T2·08 · Zero-Downtime Azure App Deployments with Slots, Feature Flags and Release Gates

**The video:** Track 2 · Block B · AZ-401 (deployments, infrastructure as code, quality and release gates).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/08-zero-downtime-deployments/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-slot-gate-flag.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - Azure: one **P0v3 Linux App Service plan, about $0.08 an hour** (list price, West US 2, 2026-12-24), billed until you tear it down.
>   One alert rule. The App Configuration store is on the Free tier. **Run `teardown.ps1` when you're done.**
> - GitHub: a **Free** org with a **public** repo.

> ⚠️ **Test organization and test subscription only.** The break-it takes the lab's checkout down until you restore it.

## The story

Tiffin Lane (fictional) delivers food and deploys forty times a day. On a Friday at 19:02 a database change renamed a column, and the
running app stopped. The new build didn't start. The rollback brought back an app that still asked for the old column. Checkout was
down for 50 minutes, until someone renamed the column back by hand.

## Five moments, five pieces

| Rewind to | What was missing | The piece | The one setting |
|---|---|---|---|
| 19:31, a rollback that took 11 minutes | the old build, still warm | **Deployment slot** | always swap *into* production |
| 19:20, a build that didn't start went to everyone | a check before the switch | **Swap warm-up** and a **release gate** | `WEBSITE_SWAP_WARMUP_PING_STATUSES = 200` |
| 19:02, the rename | a change both versions survive | **Expand and contract** | remove in a separate, later step |
| 19:00, everyone at once | a difference between deployed and released | **Feature flag** | a percentage, an owner, an end date |
| 14:00, a deleted alert rule | protection from tidying by hand | **Deployment stack** | `denyDelete`, at subscription scope |

## Prerequisites

1. A **test GitHub organization** you own, and **GitHub CLI**: `gh auth login --scopes "repo,workflow"`
2. **Azure CLI** 2.61 or later, signed in to a **test subscription** where you're Owner.
3. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>'; SubscriptionId = '<your-test-subscription-id>' }`
4. **Node.js 24** for the local tests.

## Run it (in this order)

```powershell
node tests/migration-order.mjs              # no sign-in: real SQL. Which order of steps keeps checkout up?
node --test tests/app-and-gate.test.mjs     # no sign-in: the real app and the real gate, on your machine
./scripts/deploy.ps1 -WhatIf                # changes nothing
./scripts/deploy.ps1                        # Steps 1 and 2. The hourly cost starts here
./scripts/run-releases.ps1                  # Steps 3 to 8, about 20 to 30 minutes
./scripts/break-it.ps1 -Phase Open          # Step 9: one setting gone. Asks first. Checkout goes down
./scripts/break-it.ps1 -Phase Restore       # do this right after
./scripts/verify.ps1                        # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                      # deletes the stack and everything it made, reads back. The repo is free and stays
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | The repo and two environments | `scripts/deploy.ps1` | [G1](guide/click-through.md#g1) |
| 2 | App, slot, flag store and alert, as a deployment stack | `bicep/main.bicep`, `bicep/modules/app.bicep` | [G2](guide/click-through.md#g2) |
| 3 | Version 1 goes live; the warm-up settings | `bicep/modules/app.bicep` | [G3](guide/click-through.md#g3) |
| 4 | Version 2 without its column: the gate says stop | `repos/tiffinlane-checkout/gates/gate.mjs` | [G4](guide/click-through.md#g4) |
| 5 | The right order: expand, stage, gate, swap, watch | `…/.github/workflows/release.yml` | [G5](guide/click-through.md#g5) |
| 6 | Rings: 5%, 50%, off | `…/.github/workflows/rollout.yml` | [G6](guide/click-through.md#g6) |
| 7 | Removing the old column too early: refused | `…/.github/workflows/contract.yml` | [G7](guide/click-through.md#g7) |
| 8 | An Owner tries to delete a managed resource | `scripts/run-releases.ps1` | [G8](guide/click-through.md#g8) |
| 9 | Break it: the warm-up setting is gone | `scripts/break-it.ps1` | [break-it.md](break-it.md) |

## Known limits (said honestly)

- **The database in Azure is a stand-in:** one key that lists the orders table's columns. The real SQL runs in `tests/migration-order.mjs`.
- **The app works out its own flag percentages** because it has no dependencies. In a real app, use Microsoft's feature management library.
- **One plan instance.** Health check needs two or more to take a bad one out of rotation (facts S11).
- **Deny settings only stop deletes here.** `denyWriteAndDelete` is stricter, and then the pipeline's identity must be excluded.
- **The Free flag store allows 1,000 requests a day.** Two slots asking every 30 seconds use that up in about four hours. The app then
  keeps its last good settings.
- **Region and size matter.** Our subscription had no App Service quota in five regions, and an S1 plan was too small to start two slots
  (facts L1, L3). If a deploy fails on quota, change `Location` in `scripts/config.psd1`.
- `azure-pipelines/release.yml` shows the same design in Azure Pipelines. It hasn't been run.

## Tested

**Run live on 2026-12-24** ([evidence](evidence/README.md)): the gate stopped version 2 without its column, the right order went live with 259
customer requests and 0 failed, the flag reached exactly 21 and 188 of 400 customers, the early contract and the Owner's delete were refused,
and the break-it was reproduced and restored. `verify.ps1`: all checks PASS. Azure was torn down and read back.

Offline, the same day: Bicep compiles, PowerShell, YAML and JSON parsed, actionlint clean, migration orders 6 of 6, app and gate tests 9 of 9.
