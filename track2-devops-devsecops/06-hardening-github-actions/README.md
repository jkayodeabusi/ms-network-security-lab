# T2·06 · Hardening GitHub Actions Runners and Workflows Against Supply Chain Attacks

**The video:** Track 2 · Block B · GH-200 (Secure and optimize automation; Manage GitHub Actions for the enterprise).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/06-hardening-github-actions/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-lockfile-plus-policy.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - A **GitHub organization** you own. Every step ran on **Free** on 2026-12-16, the org **policies** API (Step 4) and
>   SHA-pinning enforcement (Step 2) included (facts P29).
>   The `evaluate` (dry-run) mode for policies is **Enterprise** only.
> - `quillstack-vulnerable` is **private**, so its runs use a few minutes of your private-repo allowance (Free: 2,000 a month).
> - **Azure private networking** (Step 9, `bicep/`) is **off by default**. Turning it on needs **GitHub Team or
>   Enterprise Cloud** and **larger runners** (billed per minute), plus an Azure subscription. The VNet and NSG cost nothing.
> - No real malware, no real secret, no real third-party action is touched. Every "attack" prints a harmless marker.

> ⚠️ **Test organization only.** `apply-org-policy.ps1` changes **org-wide** Actions settings. While it's on, every
> workflow in the org that names an action by tag and has no lockfile **fails** (the T2·05 repos too, if they share
> the org). It saves a snapshot first, and `teardown.ps1` puts it back. The scripts refuse an org whose name doesn't
> contain `test`.

## The story

Quillstack (fictional SaaS with open-source SDKs; a **composite** of real incidents) writes a postmortem:

> A third-party action we pinned by tag started printing our secrets. Two days later, a fork pull request ran attacker
> code with a write token, on a runner inside our network. And our AI triage bot posted a token into a public issue.

The real incidents behind it: `tj-actions/changed-files` (**CVE-2025-30066**, March 2025, tags moved to a malicious
commit), PromptPwnd (Aikido, December 2025) and Microsoft's June 2026 research on an AI coding action. Five whys, five
layers, one control each.

## What each control does here

| Layer | Control | Stops | The one setting |
|---|---|---|---|
| The action's code | **Workflow lockfile** `actions.lock` | a moved tag running new code (incl. transitive actions) | `gh actions-lock`, `--verify` on every PR |
| The rule | **Org Actions policy** | teams skipping the lockfile; unpinned or blocked actions | allowed = selected + `!` block; SHA pinning required; Require lockfile |
| The keys | **Least-privilege `GITHUB_TOKEN`** + environment | a compromised step holding write access and deploy secrets | org default read; `permissions:` per job; `release` environment with a reviewer |
| The event | **`pull_request`** for fork code | a stranger's build script running with your token | fork approval: all external contributors; `pull_request_target` blocked by default in public repos |
| The text | **Untrusted input as env** | an issue title running as shell code | `env: TITLE: ${{ … }}` then `"$TITLE"` |
| The AI | **Agent proposes, job decides** | a prompt-injected agent using a write token | agent job has no token; a second job applies only allowlisted labels |
| The machine | **Runner isolation** | persistent self-hosted runners in your network | self-hosted: none (or selected private repos); Azure private networking for hosted runners |

## Prerequisites

1. A **test GitHub organization** you own, named with `test` in it.
2. **GitHub CLI** (`gh`) signed in, plus the lockfile extension (deploy installs it after asking):

   ```powershell
   gh auth login --scopes "repo,workflow,admin:org"
   ```
   ```powershell
   gh auth setup-git
   ```

   Teardown also needs `delete_repo`: `gh auth refresh --scopes delete_repo`.
3. **git**, **PowerShell 5.1 or 7**. Optional for Step 9: Azure CLI with Bicep.

Your org name goes in `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>' }`.

## Run it (in this order)

```powershell
./scripts/deploy.ps1 -WhatIf          # lists every repo, push, lock and environment; changes nothing
./scripts/deploy.ps1                  # 5 repos; quillstack-sdk and quillstack-fixed get actions.lock
./scripts/audit-pins.ps1              # Step 1, read-only: every uses: in the org and how it is pinned
./scripts/attack-sim.ps1              # Steps 5, 7, 8: test issues + builds in the vulnerable and fixed repos
./scripts/break-it.ps1                # Step 10, phase 1: move the v1 tag; legacy prints the marker, sdk doesn't
./scripts/apply-org-policy.ps1 -WhatIf
./scripts/apply-org-policy.ps1        # Steps 2, 4, 5, 6, 9: org-wide, snapshot first
./scripts/break-it.ps1                # phase 2: legacy now FAILS on the policy, sdk still runs the locked commit
./scripts/verify.ps1                  # PASS / FAIL / INFO per step
./scripts/break-it.ps1 -Restore       # put v1 back
./scripts/teardown.ps1                # restore the org settings, delete the policy and the lab repos
```

Approve the `release` environment on the fixed build run when you want to see it continue (Step 5).

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Pin audit | `scripts/audit-pins.ps1` | — |
| 2 | Allowed actions + `!` block + SHA pinning | `scripts/apply-org-policy.ps1` | [G2](guide/click-through.md#g2) |
| 3 | Lockfile + `--verify` on PRs + CODEOWNERS | `repos/quillstack-sdk/.github/` | [G3](guide/click-through.md#g3) |
| 4 | Require lockfile policy | `scripts/apply-org-policy.ps1` | [G4](guide/click-through.md#g4) |
| 5 | Token read by default, per-job permissions, environment | `repos/quillstack-fixed/.github/workflows/build.yml` | [G5](guide/click-through.md#g5) |
| 6 | Fork PRs: `pull_request`, approval | `repos/quillstack-fixed/.github/workflows/pr-ci.yml` | [G6](guide/click-through.md#g6) |
| 7 | Script injection | `repos/quillstack-*/.github/workflows/issue-triage.yml` | [G7](guide/click-through.md#g7) |
| 8 | AI triage: propose vs decide | `repos/quillstack-*/.github/workflows/ai-triage.yml`, `tools/naive-agent.py` | [G8](guide/click-through.md#g8) |
| 9 | Runners: self-hosted none; Azure private networking | `scripts/apply-org-policy.ps1`, `bicep/main.bicep` | [G9](guide/click-through.md#g9) |
| 10 | Tag rewrite replay | `scripts/break-it.ps1` | [break-it.md](break-it.md) |

## Folder map

```
repos/setup-tool             the demo action (v1), in YOUR test org
repos/quillstack-sdk         caller of setup-tool@v1, onboarded to actions.lock (written at deploy time)
repos/quillstack-legacy      the same caller, no lockfile
repos/quillstack-vulnerable  issue-triage, ai-triage, build, pr-target: the vulnerable versions (private repo)
repos/quillstack-fixed       the same four jobs fixed (pr-ci replaces pr-target), onboarded to actions.lock
scripts/                     config, deploy, audit-pins, attack-sim, apply-org-policy, break-it, verify, teardown
bicep/                       optional Azure private networking (enable_private_networking = false)
guide/                       click-through for settings pages, with the screenshot list
architecture/                diagram, solution report, ADR, threat notes, interactive report
evidence/                    real output, dated
```

## Known limits (said honestly)

- **The AI is a stand-in.** `naive-agent.py` follows instructions in issue text on purpose and calls no model, so the
  demo repeats exactly. Real agents are less predictable, which is the argument for the architecture, not against it.
- **Lockfiles cover step-level `uses:` only.** They don't pin reusable workflows (pin those by SHA, T2·05) and don't
  tell you an action is safe (facts P4, P30).
- **SHA pinning is org-wide.** While `apply-org-policy.ps1` is in force, every other repo in the org that uses tag
  refs without a lockfile fails at startup (T2·05's labs included). `teardown.ps1` restores the org snapshot.
- **Live fork PR test** needs a second GitHub account; Step 6 checks the settings and files instead (guide G6).
- **The triage jobs carry a lab safety rail** (`github.event.sender.login == vars.LAB_TRIGGER_USER`) so only you can
  trigger them. It's not part of the lesson. Never gate on `author_association`: it skipped the org owner's own issues
  when their membership was private (facts P33).

## Tested

Run end to end on 2026-12-16 in a test org on the **Free** plan: deploy, pin audit, attack simulation, break-it with the
org policy off, org policy applied, break-it with it on, `verify.ps1` (**all checks PASS**), restore, then `teardown.ps1 -KeepRepos`
(org settings back to the snapshot, read back and checked; T2·05's CI green again). Output is in
[evidence/](evidence/README.md) and the screenshots are in the [guide](guide/click-through.md) (19 of 21).

| Step | Result |
|---|---|
| 1 | 23 `uses:` lines, 16 movable refs not covered by a lockfile |
| 2 | REST stored `!tj-actions/changed-files@*`; a tag-pinned repo with no lockfile hits **Startup failure** naming all three rules |
| 3 | `gh actions-lock` wrote the lock (transitive `setup-node` included) and rewrote `actions/checkout@v7` → `@v7.0.1` |
| 4 | Require lockfile policy created by REST on a Free org, Active on the three callers |
| 5 | fixed token `Contents: read`, `Metadata: read`; vulnerable token write on five scopes; release waits for a reviewer |
| 7 | vulnerable printed `T206-42-INJECTED`; fixed printed the title as text |
| 8 | vulnerable agent renamed the issue and added `security-exempt`; fixed apply job printed `T206-LABEL-REFUSED` |
| 10 | policy off: legacy ran the moved tag (marker), sdk used the locked commit (no marker). Policy on: legacy blocked, sdk fine |

Not run live: the fork PR test (needs a second account) and Azure private networking (needs Team/Enterprise Cloud).
