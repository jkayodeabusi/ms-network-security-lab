# T2·13 · Securing Open Source Dependencies with Dependabot and Dependency Review

**The video:** Track 2 · Block C · GH-500 (supply chain security, 15–20%).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/13-dependabot-dependency-review/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-exploited-first.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - Every step is **free**: one public repo in a Free org.
> - On private repos, alerts, updates and the SBOM stay free. The review action and your own auto-triage rules need **GitHub Code Security**
>   (30 USD per active committer per month).
> - **Not used here:** GitHub's own licence policies and the package firewall (both Enterprise; the firewall is a preview).

> ⚠️ **The packages are from January 2021, on purpose.** They're only *listed* in the repo. No script installs or runs them. Please don't either.

## The story

Larkmoor Freight (fictional) plans delivery routes. Its repo has 333 open alerts, and the team works from the newest one down. The alert that
matters is number 331: a package nobody at Larkmoor chose, already used in real attacks, and "only" rated high.

**The numbers are real.** This is what Dependabot raised in our test repo on 2026-12-24, for packages as they were in January 2021:

| The same 333 alerts, sorted by | `systeminformation` CVE-2021-21315 is number |
|---|---|
| date, newest first | **331** |
| severity | **181** |
| EPSS, the chance of an attack in the next 30 days | **2** |
| GitHub's own default, "Most important" | **2** |

## What each piece does

| Piece | Its job | What it stops | The one setting | Plan |
|---|---|---|---|---|
| **Dependency graph + SBOM** | the list of everything you ship | "do we use that?" on a Friday evening | **Export SBOM** | free |
| **Dependabot alerts** | compare that list with known holes | a hole nobody told you about | don't sort by date | free |
| **CISA's list (KEV)** | says what attackers use already | working on the wrong alert | our `tools/rank.mjs` | free |
| **Auto-triage rules** | close or snooze the noise | alert fatigue | the preset for development packages | preset free; your own: free on public |
| **Dependabot updates** | open the pull request for you | 300 small updates by hand | `groups`, `cooldown` | free |
| **Dependency review** | reads what a pull request adds | a new hole, a wrong licence | `fail-on-severity`, and **no** `warn-only` | free on public |
| **Private reporting** | a door for people who find a hole | a public issue with an exploit in it | **Private vulnerability reporting** | free on public |

## Prerequisites

1. A **test GitHub organization** you own (its name must contain `test`), and **GitHub CLI**: `gh auth login --scopes "repo,workflow"`
2. **Node.js 24** and git.
3. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>' }`

## Run it (in this order)

```powershell
node --test tests/lab.test.mjs               # no sign-in, nothing to install: 11 tests
node tools/rank.mjs evidence/snapshot-before.json evidence/snapshot-kev.json   # the table above
./scripts/deploy.ps1 -WhatIf                 # changes nothing
./scripts/deploy.ps1                         # Steps 1 to 3: alerts, order, SBOM (about 4 minutes)
./scripts/gate.ps1                           # Steps 4 to 6: gate, update, two refusals (about 9 minutes)
./scripts/break-it.ps1 -Phase Open           # Step 7. Asks first
./scripts/break-it.ps1 -Phase Restore        # do this right after
./scripts/verify.ps1                         # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                       # archives the free repo, so Dependabot stops. Can be undone
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Alerts on, and a private door | `scripts/deploy.ps1` | [G1](guide/click-through.md#g1) |
| 2 | The order | `tools/rank.mjs` | [G2](guide/click-through.md#g2) |
| 3 | The parts list and its licences | `tools/licences.mjs` | [G3](guide/click-through.md#g3) |
| 4 | The gate, and a rule for the noise | `security/dependency-gate.json`, `.github/dependency-review.yml` | [G4](guide/click-through.md#g4) |
| 5 | One big update | `.github/dependabot.yml`, `fixes/update`, `fixes/exceptions` | [G5](guide/click-through.md#g5) |
| 6 | Two newcomers, refused | `fixes/agent`, `fixes/waybill` | [G6](guide/click-through.md#g6) |
| 7 | Break it: `warn-only: true` | `scripts/break-it.ps1` | [break-it.md](break-it.md) |

**Why `.seed`?** GitHub reads every `package-lock.json` it finds. With the real names, this labs repo would get hundreds of alerts itself.
`deploy.ps1` gives the files their real names in the test repo.

## What the live run taught us

- **Dependabot's own update was refused by our gate.** Its grouped security update (22 updates) moved `websocket-driver` to 0.7.5. That closes an old
  hole, but 0.7.5 has a newer critical one, and the licence problem was in there too ([log](evidence/live/review-dependabot-update.txt)).
- **GitHub's default order was already right.** "Most important" shows the exploited package at number 2. Sorting by date is what hides it.
- **Dependabot starts at once.** `dependabot.yml` alone opened six version updates in the first two minutes, before we turned on security updates.
- **30 more alerts were closed by GitHub's preset** for development packages. They're not in the 333.

## Known limits (said honestly)

- **New advisories arrive every day**, so your numbers will differ. `tools/predict.mjs` estimates them without a repo: it said 325, Dependabot said 333.
- **EPSS is a forecast, not a fact.** 10% is our line, not a standard.
- **We didn't test the app after the big update.** Only its package lists. Real code needs changes for new major versions, and its own tests.
- **"The assistant's package" was chosen by us.** No AI wrote that pull request.
- **A pull request can change the gate's rules file.** Give the file an owner (T2·02), or keep it in another repo.
- The licence list is an example, not legal advice.

## Tested

**Run live on 2026-12-24** in a test organization: `verify.ps1` 12 PASS, 2 INFO, and the break-it twice ([evidence](evidence/README.md)). The repo is
archived now. The first run had a third licence exception (`tv4`). GitHub reads that licence as fine, so we took it out before the second break-it.
The auto-triage rule in G4 was only looked at, not created. Also: 11 of 11 tests, PowerShell, YAML and JSON parsed, actionlint clean.
