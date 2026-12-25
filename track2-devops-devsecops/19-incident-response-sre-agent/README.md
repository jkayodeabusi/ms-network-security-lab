# T2·19 · AI-Assisted Incident Response on Azure with Application Insights and SRE Agent

**The video:** Track 2 · Block D · AZ-401 (distributed tracing, KQL, Azure SRE Agent, Observability Agent, pipeline health).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/19-incident-response-sre-agent/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-review-first.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - One **P0v3 Linux plan**, billed per hour until `teardown.ps1`: about 0.08 USD an hour. Traces and the alert add a few cents.
> - **Azure SRE Agent is paid**: 4 agent units an hour, from creation until you delete it, plus units for its work. **Off by default** (`EnableSreAgent`).
> - The **Observability Agent** is billed in credits. No script here uses it.

> ⚠️ **The responder is not Azure SRE Agent.** It's a small script that always wants to restart the busiest service. It's wrong on purpose, so you can see what the
> run mode does. We make no claim about how the real agent would answer.

## The story

Velvet Row (fictional) sells theatre tickets. At 21:00 a new release shows a price on every seat. The tests are green, and the page gets six times slower.
Three suspects: the **shop** (new release), **seats** (very busy), and the **mailer** (15 errors a minute). Something offers to restart one of them. Would you let it?

## What each piece does

| Piece | Its job | What it stops | The one setting |
|---|---|---|---|
| **Application Insights** | one trace for each page, through every service | guessing | `tracesPerSecond: 0` in a small lab |
| **Alert** | wakes somebody up | hearing it from customers | p95 of the pages over 500 ms |
| **Five queries** (`kql/`) | when, what, who, slow or busy, one page | running to the loudest service | `application_Version` on every trace |
| **Responder** (stand-in) | numbers and a proposal, in an issue | the first blind minutes | `mode: review` |
| **A test that counts calls** | goes red when a page makes more than 3 | the same mistake next month | – |
| **Alarm workflow** | a failed deploy becomes an issue | a release that never arrived | `workflow_run` |

## Prerequisites

1. A **test GitHub organization** (its name must contain `test`), and **GitHub CLI**: `gh auth login --scopes "repo,workflow"`
2. **Azure CLI** with Bicep, signed in to a **test subscription**. You need **Owner**, or Contributor plus User Access Administrator, because the lab gives two roles.
3. **Node.js 24** and git.
4. `scripts/config.local.psd1` (git-ignored): `@{ Org = '…'; SubscriptionId = '…' }`

## Run it (in this order, in one go: about 90 minutes)

```powershell
node --test tests/lab.test.mjs               # no sign-in: 7 tests
./scripts/deploy.ps1 -WhatIf                 # changes nothing in Azure
./scripts/deploy.ps1                         # Steps 1 and 2. Billing starts here
node tools/load.mjs https://<your-shop>.azurewebsites.net 75     # in a second window: 3 visitors a second. Wait 10 minutes
./scripts/release.ps1 -Version 2             # Step 3: the new release
./scripts/respond.ps1                        # Step 5: waits for the alert, then starts the responder
./scripts/look.ps1                           # Step 4: the five questions
./scripts/break-it.ps1 -Phase Open           # Step 6: one word. Asks first
./scripts/break-it.ps1 -Phase Restore        #         do this right after
./scripts/release.ps1 -Version 3             # Step 7: pull request, test, deploy
./scripts/report.ps1 -FailOnce               #         the night in numbers, and the pipeline's own alarm
./scripts/verify.ps1                         # when the alert has resolved
./scripts/teardown.ps1                       # deletes the resource group. Asks first
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Three services | `bicep/modules/apps.bicep` | [G1](guide/click-through.md#g1) |
| 2 | Traces, alert, workbook | `bicep/modules/watch.bicep`, `app/telemetry.js` | [G2](guide/click-through.md#g2) |
| 3 | The new release | `releases/2/` | [G3](guide/click-through.md#g3) |
| 4 | Five questions | `repos/velvetrow-tickets/kql/` | [G4](guide/click-through.md#g4) |
| 5 | The alert and the responder | `responder/` | [G5](guide/click-through.md#g5) |
| 6 | Break it: one word | `scripts/break-it.ps1` | [break-it.md](break-it.md) |
| 7 | The fix, and the pipeline's health | `releases/3/`, `scripts/report.ps1` | [G7](guide/click-through.md#g7) |
| 8 | The real agents | `bicep/modules/sre-agent.bicep` | [G8](guide/click-through.md#g8) |

## What we measured

| | Release 1 | Release 2 | Release 3 |
|---|---|---|---|
| p95 of a page | 151 ms | **913 ms** | 69 ms |
| Calls to `seats` for one page | 2 | **25** | 2, side by side |
| One call to `seats` (p95) | 73 ms | 42 ms | – |
| Errors of the mailer, a minute | 15 | 15 | 15 |

![The whole evening](guide/img/g7-board.png)

## What the live run taught us

- **The first bell can keep the second one quiet.** A stateful alert doesn't fire again until it has resolved. On our first try, the slow release came back within minutes, and nothing rang. **Deleting the rule and creating it again under the same name didn't help**: 14 minutes, silent. The same rule under a **new name** fired on its first check. The rule with the old name had kept its open alert, and closed it after the fix.
- **Our own push put release 1 back during the incident.** A push to `main` deploys. We only wanted to change a query. So: `app/**` triggers a deploy, and a hotfix of anything else must not carry an old `app/`.
- **By default, the library keeps about 5 traces a second.** On our first try only about 1 page in 13 was stored. The numbers looked calm; they were just few. Use `itemCount`, or switch it off in a small lab.
- **A log alert every minute was refused**, because the table had no data yet. Every 5 minutes works from the start.
- **The very first push started a deploy before Azure existed.** `deploy.yml` now waits until `APP_NAMES` is set.

## Known limits (said honestly)

- **We didn't run Azure SRE Agent or the Observability Agent.** The Bicep module for the SRE Agent compiles, but it was never deployed.
- **Our script starts the responder.** A real SRE Agent looks for new alerts every minute by itself.
- **The minutes between the steps aren't a result.** We took pictures in between. Read the p95 and the call counts, not the "time to restore".
- The visitors are a script: three pages a second, from one place.
- Held seats live in memory on purpose, so that a restart hurts. A real shop would keep them in a database.

## Tested

**Run live on 2026-12-25 (UTC)** in a test organization and a test subscription: `verify.ps1` 12 PASS, 1 INFO ([evidence](evidence/README.md)).
Also: 7 of 7 lab tests, the repo's own test, Bicep, PowerShell, YAML and JSON parsed, actionlint clean.
