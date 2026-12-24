# T2·12 · Finding Code Vulnerabilities with GitHub CodeQL and Copilot Autofix

**The video:** Track 2 · Block C · GH-500 (Code Security), AZ-401 (security scanning).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/12-codeql-copilot-autofix/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-tests-judge-the-fix.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - Every step is **free**: one public repo in a Free org. CodeQL and Copilot Autofix are free on public repos, with no Copilot licence.
> - On private repos you need **GitHub Code Security**: 30 USD per active committer per month, on Team or Enterprise.
> - **Off, and not used here:** agentic autofix and AI Scan. Both use AI credits, and AI Scan is a preview.

> ⚠️ **The app is broken on purpose.** The lab scans it and runs its tests. Never put it on a server. Use a test organization only.

## The story

Ellery Bay (fictional) lets residents look up building permits. A resident called O'Brien gets an error, every time. The help desk writes
"special characters not supported" and closes the ticket. Two years later a security test finds out what that error really was: anyone
could read every record, protected addresses included.

## What each piece does

| Piece | Its job | What it stops | The one setting | Plan |
|---|---|---|---|---|
| **CodeQL** | follows a value from the web request to the database | a hole that no test looks for | `security-extended` | free on public |
| **Our own query** | teaches CodeQL a library it doesn't know | the same hole behind `lookup()` | `isSink`: the dangerous argument | free on public |
| **SARIF upload** | puts another scanner in the same list | what CodeQL doesn't read (`.sql`) | `category`, one per tool | free on public |
| **Copilot Autofix** | writes a first draft of the fix | an alert that waits for months | a person reads the diff | free on public |
| **Two tests** | decide if a fix is a fix | a closed alert with the hole still open | the strange name, and the attack | free |
| **Dismissal** | closes an alert that is right but harmless | the same discussion every month | a sentence a stranger can check | free |
| **The gate** | no merge while an alert is open | a new hole | **Security alerts: High or higher** | free on public repos |

## Prerequisites

1. A **test GitHub organization** you own (its name must contain `test`), and **GitHub CLI**: `gh auth login --scopes "repo,workflow"`
2. **Node.js 24** and git.
3. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>' }`

## Run it (in this order)

```powershell
node --test tests/portal.test.mjs            # no sign-in, nothing to install: 9 tests, a real SQL database in memory
bash tests/codeql-local.sh <codeql> <folder> # optional: all scans on your machine, needs the free CodeQL bundle
./scripts/deploy.ps1 -WhatIf                 # changes nothing
./scripts/deploy.ps1                         # Steps 1 and 2: the repo and the first scan
./scripts/fixes.ps1 -Phase Propose           # Steps 3 and 4: Autofix, two bad fixes, one table
./scripts/fixes.ps1 -Phase Merge             # read the diff first. If Autofix had no answer: -Fix parameter
./scripts/triage.ps1                         # Steps 5 and 6: fix, dismiss, gate
./scripts/break-it.ps1 -Phase Open           # Step 7. Asks first
./scripts/break-it.ps1 -Phase Restore        # do this right after
./scripts/verify.ps1                         # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                       # stops the weekly scan. The free repo stays
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | The portal and its scan workflow | `repos/ellery-portal/.github/workflows/codeql.yml` | [G1](guide/click-through.md#g1) |
| 2 | The first scan: four alerts from three rules | `scripts/deploy.ps1`, `.github/codeql/queries/OldRecordsLookup.ql`, `checks/grants.mjs` | [G2](guide/click-through.md#g2) |
| 3 | Copilot Autofix writes a draft | `scripts/fixes.ps1` | [G3](guide/click-through.md#g3) |
| 4 | Three fixes, two tests | `fixes/`, `fixes/odd-names/test/odd-names.test.js` | [G4](guide/click-through.md#g4) |
| 5 | Fix two, dismiss one | `scripts/triage.ps1` | [G5](guide/click-through.md#g5) |
| 6 | The gate | `security/code-scanning-gate.json` | [G6](guide/click-through.md#g6) |
| 7 | Break it: "Security alerts: None" | `scripts/break-it.ps1` | [break-it.md](break-it.md) |

## Known limits (said honestly)

- **The pull request check only counts new alerts.** It was green on both bad fixes, even where the old hole was still open. The tests were not.
- **Autofix can answer differently each time,** or not at all. The two bad fixes in `fixes/` were written by us. They're not Copilot's.
- **"The old cleaner makes the alert go away"** is true for CodeQL 2.27.7. A later version may behave differently. That's one more reason for the test.
- **The gate doesn't cover merge queue groups,** and only counts alerts whose lines are all inside the pull request's diff.
- `@ellery-bay/records` is made up and not on npm. Don't install it. The tests use stand-ins.
- CodeQL finds known shapes of bugs. It doesn't know who is *allowed* to see a permit.

## Tested

**Run live on 2026-12-24** in a test organization on the Free plan ([evidence](evidence/README.md)):

| Fix | Our two tests | The old alert | CodeQL's check on the pull request |
|---|---|---|---|
| Copilot Autofix (a parameter) | pass | gone | green |
| Strip the quotes (ours, bad) | **fail** | still open | **green** |
| The old cleaner (ours, bad) | **fail** | **gone** | **green** |

`verify.ps1`: 12 PASS, 1 INFO. The whole run takes about 20 minutes, mostly scans.
Also: 9 of 9 tests, eight scans with the CodeQL 2.27.7 tool on one machine, PowerShell, YAML and JSON parsed, actionlint clean.
