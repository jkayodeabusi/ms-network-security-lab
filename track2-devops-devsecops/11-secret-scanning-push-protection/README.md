# T2·11 · Stopping Leaked Secrets with GitHub Secret Scanning and Push Protection

**The video:** Track 2 · Block C · GH-500 (Secret Protection), AZ-401 (security scanning).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/11-secret-scanning-push-protection/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-second-person-for-bypass.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - Steps 1 to 6 are **free**: one public repo in a Free org.
> - Step 7 is **paid and off by default**: GitHub Secret Protection, 19 USD per active committer per month, on Team or Enterprise.
>   It holds custom patterns, reviewers for every bypass, validity checks for partners' keys, and AI-detected passwords.
> - Blocking AI-detected passwords at push time is a **preview** and also uses AI credits. It stays off, even with `-Enable`.

> ⚠️ **Test organization only, and never a real key.** The lab makes a repo public and pushes keys on purpose. They're GitHub's own sample
> token and a format we made up. They open nothing. The scripts put them together when they run, so this repo contains none.

## The story

Marigold Pay (fictional) pays out money to market traders. One Friday a payout key goes into a file, and the next commit deletes it. A year
later the repo becomes public. The file is gone. The key isn't. And in the drawer: 300 old alerts that nobody has opened.

## What each piece does

| Piece | Its job | What it stops | The one setting | Plan |
|---|---|---|---|---|
| **Secret scanning** | reads the whole history, every branch | a key that was "deleted" | on for every repo | free on public |
| **Rotation** | makes the old key useless | everyone who already copied it | close as **revoked** only after a 401 | free |
| **Push protection** | refuses the push | a key that never gets in | who can bypass | free on public |
| **House-key check** | knows your own format | keys GitHub has never heard of | every commit, not only the last | free |
| **Custom pattern** | the same, before the push | the same, earlier | push protection on the pattern | paid |
| **Delegated bypass** | a second person | "it's used in tests" | the reviewers' team | paid |
| **AI-detected secrets** | finds passwords with no pattern | `tulip-monday-41` | alerts first, blocking later | paid |

## Prerequisites

1. A **test GitHub organization** you own (its name must contain `test`), and **GitHub CLI**: `gh auth login --scopes "repo,workflow"`
2. **Node.js 24** and git.
3. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>' }`

## Run it (in this order)

```powershell
node --test tests/secrets.test.mjs                          # no sign-in: 9 tests with real git
node tools/made-up-alerts.mjs | node tools/triage.mjs       # no sign-in: 300 sample alerts, five piles
./scripts/deploy.ps1 -WhatIf                                # changes nothing
./scripts/deploy.ps1                                        # Steps 1 and 2. Prints the alert's number
./scripts/rotate.ps1 -Alert 1 -For History                  # Step 3
./scripts/run-moves.ps1                                     # Steps 4 and 5
./scripts/break-it.ps1 -Phase Open                          # Step 6. Asks first
./scripts/break-it.ps1 -Phase Restore                       # do this right after
./scripts/triage-alerts.ps1                                 # read-only: your org's own piles
./scripts/enable-secret-protection.ps1                      # Step 7: only shows the paid configuration
./scripts/verify.ps1                                        # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                                      # turns off anything paid. The free repo stays
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | A key goes in, and the next commit deletes it | `scripts/deploy.ps1` | [G1](guide/click-through.md#g1) |
| 2 | The repo goes public; the scan reads the history | `scripts/deploy.ps1` | [G2](guide/click-through.md#g2) |
| 3 | Rotate, prove, then close | `scripts/rotate.ps1` | [G3](guide/click-through.md#g3) |
| 4 | The push is refused; fix the commit | `scripts/run-moves.ps1` | [G4](guide/click-through.md#g4) |
| 5 | Our own key format | `repos/marigold-payouts/gates/house-keys.mjs` | [G5](guide/click-through.md#g5) |
| 6 | Break it: "It's used in tests" | `scripts/break-it.ps1` | [break-it.md](break-it.md) |
| 7 | A second person (paid) | `security/secret-protection.config.json`, `scripts/enable-secret-protection.ps1` | [G7](guide/click-through.md#g7) |

## Known limits (said honestly)

- **Step 7 has never been run.** Our test org is on the Free plan. The field names come from GitHub's published REST description.
- **The house-key check is late.** It runs after the push, so on a public repo the key is already out. The local hook is earlier, but
  anyone can skip a hook. Only push protection is early *and* on the server.
- **The partner is a stand-in.** `tools/desk.mjs` answers 200 or 401 on your machine. Real rotation happens at the company that issued the key.
- **`.github/secret_scanning.yml` can switch scanning off for a folder**, and push protection with it. This lab doesn't use it. If you
  do, give the file an owner in CODEOWNERS (T2·02).
- Push protection has gaps: old token formats, very large pushes, pushes it has no time to scan (facts B9).

## Tested

**Run live on 2026-12-24** in a test organization on the Free plan: `verify.ps1` 9 PASS, 1 INFO ([evidence](evidence/README.md)).
The alert for the "deleted" key was there seconds after the repo went public. Step 7 (paid) was only shown, never sent.
Also: 9 of 9 tests with real git, PowerShell, YAML and JSON parsed, actionlint clean.
