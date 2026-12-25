# T2·14 · Rolling Out GitHub Advanced Security Across 1,400 Repositories

**The video:** Track 2 · Block C · GH-500 (security operations, 15–20%; suites administration, 10–15%).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/14-rolling-out-github-advanced-security/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-prevent-first.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - Every step is **free**: six small **public** repos in a Free org.
> - On private repos you need **GitHub Code Security** (30 USD) and **Secret Protection** (19 USD) per active committer per month.
> - **GitHub's own campaigns, security overview and org-wide rulesets** need GitHub Team or Enterprise. On Free, the pages answer 404.
>   We do the same work with issues and the API. `scripts/paid-campaign.ps1` shows the real request and sends nothing, unless you pass `-Enable`.

> ⚠️ **The six services have holes on purpose.** Don't run them on a machine that others can reach.

## The story

Brackenfold Hotels (fictional) has 1,400 repos. Security switched on every scanner on one Monday and opened 3,000 tickets. By Friday, most were
closed as "won't fix". Nothing was fixed. This lab does it again, in the right order.

**Two sizes, and we never mix them:**

| | Where it comes from |
|---|---|
| **6 repos, 8 alerts** | real: our test organization, 2026-12-24 |
| **1,400 repos, 3,000 alerts** | **made up**, by `tools/made-up-fleet.mjs`. Always the same numbers, to show how the tools behave at that size |

## What each piece does

| Piece | Its job | What it stops | The one setting | Plan |
|---|---|---|---|---|
| **Security configuration** | one set of switches for many repos | 1,400 settings pages | **Enforce configuration** | free, public repos |
| **Security manager role** | sees every repo, manages every alert, writes no code | making the security team org owners | a team, not a person | free |
| **CodeQL default setup** | scans without a workflow file | 1,400 pull requests with YAML | `allow_advanced`: keep a team's own scan | free, public repos |
| **Campaign** | one class of alert, everywhere, with an owner and a date | 3,000 tickets without an order | one class only | Team or Enterprise; ours is home-made |
| **Copilot Autofix** | writes the draft | the same fix, typed 251 times | a test judges it | free, public repos |
| **Ruleset** | refuses **new** alerts | the same hole again next week | security alerts: **High or higher** | free on public repos, one per repo |
| **Prevent direct alert dismissals** | closing an alert needs a second person | "won't fix", 3,000 times | one line in the configuration | works on our Free org's public repos |

## Prerequisites

1. A **test GitHub organization** you own (its name must contain `test`), and **GitHub CLI**: `gh auth login --scopes "repo,workflow,admin:org"`
2. **Node.js 24** and git.
3. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>' }`

## Run it (in this order)

```powershell
node --test tests/lab.test.mjs               # no sign-in, nothing to install: 10 tests
./scripts/deploy.ps1 -WhatIf                 # changes nothing
./scripts/deploy.ps1                         # Steps 1 and 2: who goes first, and prevention for everybody
./scripts/scan.ps1                           # Step 3: CodeQL
./scripts/campaign.ps1 -Phase Start          # Steps 4 and 5: issues, drafts, one test for all
./scripts/campaign.ps1 -Phase Merge          # after you have read the diffs. Merges only what is green
./scripts/campaign.ps1 -Phase Merge -Repair  # puts the shared fix on the red ones
./scripts/gate.ps1                           # Step 6
./scripts/break-it.ps1 -Phase Open           # Step 7. Asks first
./scripts/break-it.ps1 -Phase Restore        # do this right after
./scripts/verify.ps1                         # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                       # nothing to pay; stops the scans and takes the role away
```

The whole chain took us about 15 minutes, waiting for CodeQL included. The scripts attach the configurations to the six lab repos only, never to "all".

**The 1,400-repo tools, without GitHub:**

```powershell
node tools/made-up-fleet.mjs repos > fleet.json;   node tools/waves.mjs fleet.json --day 2026-12-24
node tools/made-up-fleet.mjs alerts > alerts.json; node tools/campaign.mjs alerts.json --day 2026-12-24
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Who goes first | `tools/waves.mjs` | [G1](guide/click-through.md#g1) |
| 2 | Prevention for everybody, and a security team | `security/1-prevent.json` | [G2](guide/click-through.md#g2) |
| 3 | Scanning, wave by wave | `security/2-scan.json` | [G3](guide/click-through.md#g3) |
| 4 | One class, an owner, a date | `campaign/GUIDE.md`, `tools/campaign.mjs` | [G4](guide/click-through.md#g4) |
| 5 | Drafts by Copilot Autofix, judged by one test | `campaign/repo/test`, `fixes/stay-inside` | [G5](guide/click-through.md#g5) |
| 6 | A gate for new alerts only | `security/new-alerts-gate.json` | [G6](guide/click-through.md#g6) |
| 7 | Break it: anybody can dismiss | `scripts/break-it.ps1` | [break-it.md](break-it.md) |

## What the live run taught us

- **All four AI drafts closed the hole. CodeQL still refused two of them.** The two with `String(name)` in them were accepted, the two without weren't.
  Our own fix is accepted without `String`, because it has no second condition in the `if`. For a person, all of them do the same.
- **No alert doesn't mean no hole.** Our first version read the address with `new URL(...).searchParams`. CodeQL's default queries reported 1 of the
  8 holes we had put in. With `url.parse` they reported all 8. Same holes ([test](tests/blind-spot.js), [output](evidence/codeql-local.txt)).
- **CodeQL's check changes its mind.** It says "neutral" first, and "success" or "failure" when every language is in. A script that reads too early
  gets it wrong. Ours did.
- **The new product switches are for paid plans.** `code_security` and `secret_protection` answered HTTP 400 on Free. `advanced_security` works.
- **Enforced is enforced.** A repo admin's API request was refused with HTTP 422. (GitHub's docs say it would look like a success and change nothing.)

## Known limits (said honestly)

- **Six repos aren't 1,400.** The waves and the campaign plan were calculated on made-up data, not run on real repos.
- **"The helper" is ours.** We wrote a small workflow that closes alerts, to stand in for a tidy bot.
- **One person played every role.** With real teams, a dismissal becomes a request that somebody else answers. We proved the refusal, not the approval.
- **An owner can still dismiss directly.** So can a security manager. That's by design.
- We reviewed four diffs. Reading 25 in a row is harder, so keep the batches small.

## Tested

**Run live on 2026-12-24** in a test organization: `verify.ps1` 14 PASS, 1 INFO, 1 SKIP (the paid part) ([evidence](evidence/README.md)). The first
tries had three mistakes of ours, and we kept the two logs that show them. The role, the configurations and the scans are gone from the repos now. Also: 10 of 10 tests, four
states scanned with CodeQL on our own machine, PowerShell, YAML and JSON parsed, actionlint clean.
