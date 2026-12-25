# T2·02 · Protecting GitHub Branches with Rulesets, CODEOWNERS and Merge Queue

**The video:** Track 2 · Block A · AZ-401 (source control strategy), GH-100 (rulesets).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/02-rulesets-codeowners-merge-queue/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-rulesets-empty-bypass.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - Everything in the main path runs in a **Free** GitHub org with a **public** test repo: rulesets, CODEOWNERS, merge queue.
> - Off by default because they need a paid plan: **push rulesets** (Team or Enterprise Cloud, private/internal repos) and the
>   **org ruleset** (Team or Enterprise; its *evaluate* mode is Enterprise only).
> - The GitHub-hosted runner is free for public repos. No Azure resources.

> ⚠️ **Test organization only.** `break-it.ps1` force-pushes over `main` on purpose, in the lab repo only (it checks the
> repo's topic), and puts it back. The scripts refuse an org whose name doesn't contain `test`.

## The story

Tillbridge (fictional) moves money for small shops. On Thursday Lena merged a one-line security fix. On Friday Marcus, on
an old laptop, typed `git push --force`. The fix vanished from `main`, the release went out at six, and the bug was live
again. We build the road that commit should have travelled, then send the same push down it.

## What each control does here

| Checkpoint | Control | Stops | The one setting |
|---|---|---|---|
| 1 · Laptop | **pre-push hook** | honest mistakes (skippable with `--no-verify`) | `core.hooksPath` |
| 2 · The push | **Branch ruleset** | force-pushes, deletions, direct pushes | an empty bypass list |
| 2 · The release | **Tag ruleset** | a release tag that moves | `v*`: no update, no delete |
| 3 · Review | **CODEOWNERS** | a rubber-stamp approval | the last matching line wins |
| 4 · Proof | **Required check** `test` | broken code with a nice review | expected source: GitHub Actions |
| 5 · Together | **Merge queue** | two green PRs that break main | the `merge_group` trigger |
| Everywhere | **Org ruleset, push rules** (optional) | the 39 repos nobody checked | *evaluate* first |
| Afterwards | **Bypass audit** | a quiet exception | run it weekly |

[AI workload] The Copilot cloud agent travels the same road: one branch, no self-approval, no merge (facts C1, C2).

## Prerequisites

1. For the local proofs: **Git** and **Node 20+**. No account.
2. For the rest: a **test GitHub organization** you own, and **GitHub CLI**:

   ```powershell
   gh auth login --scopes "repo,workflow,admin:org"
   ```
   ```powershell
   gh auth setup-git
   ```
3. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>' }`.
4. To see a PR merge through the queue you need a **second account** to approve it (guide G5).

## Run it (in this order)

```bash
bash tests/local-proofs.sh                   # no GitHub needed: the lost fix, the skipped hook, two green PRs, the "deleted" secret
```

```powershell
./scripts/deploy.ps1                         # Steps 1-2: teams, repo, CODEOWNERS, two honest commits
./scripts/break-it.ps1 -Phase Before         # Step 8a: the force-push works, the fix is gone (then restored)
./scripts/apply-rulesets.ps1                 # Steps 3-6: rulesets/*.json
./scripts/prove-rules.ps1                    # Step 7: five tries, five refusals
./scripts/break-it.ps1 -Phase After          # Step 8b: refused
./scripts/break-it.ps1 -Phase Bypass         # Step 8c: one admin bypass, and it works again (then restored)
./scripts/bypass-audit.ps1 -Period day       # Step 9: the bypass is on record (exit code 1)
./scripts/prove-azure-repos.ps1 -Organization https://dev.azure.com/<org> -Project <project>   # Step 10, optional
./scripts/verify.ps1                         # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                       # asks before each delete
```

Every script that changes something takes `-WhatIf`.

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Teams and the repo with its history | `scripts/deploy.ps1` | [G1](guide/click-through.md#g1) |
| 2 | Code owners | `repos/payments/.github/CODEOWNERS` | [G2](guide/click-through.md#g2) |
| 3 | Branch and tag rulesets | `rulesets/main-protection.json`, `release-tags.json` | [G3](guide/click-through.md#g3) |
| 4 | Required check from GitHub Actions only | `repos/payments/.github/workflows/ci.yml` | [G4](guide/click-through.md#g4) |
| 5 | Merge queue | `rulesets/merge-queue.json` | [G5](guide/click-through.md#g5) |
| 6 | Org ruleset and push rules (optional) | `rulesets/org-baseline.json`, `push-rules.json` | [G6](guide/click-through.md#g6) |
| 7 | Try to break every rule | `scripts/prove-rules.ps1` | [G7](guide/click-through.md#g7) |
| 8 | Break it: before, after, bypass | `scripts/break-it.ps1` | [break-it.md](break-it.md) |
| 9 | Bypass audit | `scripts/bypass-audit.ps1` | [G9](guide/click-through.md#g9) |
| 10 | The same floor in Azure Repos (optional) | `scripts/azure-repos-policies.ps1`, `prove-azure-repos.ps1` | [G10](guide/click-through.md#g10) |
| 11 | Remove a committed secret | by hand | [G11](guide/click-through.md#g11) |

## Known limits (said honestly)

- **The local proofs use plain Git.** A bare repo with `receive.denyNonFastForwards` plays the part of GitHub's "Block force
  pushes". GitHub's own refusal is shown when `break-it.ps1` runs in a test org.
- **One account can't finish a merge.** You can't approve your own PR, so `prove-rules.ps1` proves refusals. The queue's
  happy path needs a second account.
- **Signed commits are off by default.** The lab's commits are unsigned, and one unsigned commit blocks the merge (facts R7).
- **Push rules and the org ruleset were written from the REST schema** and need a paid plan to run.
- **"Delete main" is refused even without our rule:** GitHub never deletes the default branch. `verify.ps1` checks the rule itself.
- **The Rule Insights page needs Enterprise.** The API behind `bypass-audit.ps1` worked on a Free org.
- **Step 10 needs an Azure DevOps test project** and the `azure-devops` extension for Azure CLI. `prove-azure-repos.ps1` makes
  its own repo and pipeline there. They're free, so nothing deletes them, `teardown.ps1` included.

## Tested

Live on 2026-12-24 in a GitHub Free test org: `verify.ps1` all PASS, with 2 SKIPs (signed commits, and push rules / org ruleset).
Azure Repos, the same day: before the policies the force-push erased the fix; after them the force-push, a direct push and a
pull request approved by its own author were all refused ([evidence](evidence/azure-repos.txt)).
Offline the same day: 15 of 15 local proofs, every script and JSON file parsed, actionlint clean ([evidence](evidence/README.md)).
**Not run:** a full merge through the queue (needs a second account), push rules, the org ruleset.
