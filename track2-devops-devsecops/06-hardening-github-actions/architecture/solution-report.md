# T2·06 · Hardening GitHub Actions Runners and Workflows Against Supply Chain Attacks

**Solution report** · status: **built, checked offline and run in a test org 2026-12-16** (Free plan) · `verify.ps1` **all PASS** · tag restored · real output in [`../evidence/`](../evidence/), screenshots in the [guide](../guide/click-through.md)

| | |
|---|---|
| **Company** | Quillstack, SaaS with open-source SDKs (fictional; its incident is a composite of real ones) |
| **The problem** | a tag-pinned action started printing secrets; a fork PR ran attacker code with a write token on an internal runner; an AI triage bot was talked into leaking a token |
| **What must stay true** | the code that runs is the code we reviewed; untrusted input is data; nothing in a pipeline holds more than it needs |
| **Track and tags** | Track 2 · Block B · GH-200 |

## 1. Five whys, five layers
1. **Why did the action's code change?** A tag is a pointer. → **Lockfile** (`actions.lock`, GA 2026-10-28), every action incl. transitive.
2. **Why could a team skip it?** No rule. → **Org policy**: allowed list with `!` blocks, SHA pinning, **Require lockfile**.
3. **Why were the keys in reach?** `write-all` and repo-wide secrets. → **Read by default**, per-job permissions, a **release environment**.
4. **Why did a fork run our code?** `pull_request_target` + checkout of the fork. → **`pull_request`**, approval for outsiders; GitHub now blocks `pull_request_target` in public repos and checkout v7 refuses fork code there by default.
5. **Why did text become code, and an agent act on it?** → **env var** for scripts; for AI, the **agent proposes, a job decides** (Rule of Two). Plus **runner isolation**.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Know your pins | `audit-pins.ps1` | every movable ref in the org |
| 2 · Lock | `actions.lock` in sdk and fixed; `--verify` on PRs; CODEOWNERS | the commit that runs is the commit you locked |
| 3 · Make it the rule | allowed actions, `!` block, SHA pinning, Require lockfile | unlocked callers can't run |
| 4 · Shrink the keys | token read, per-job permissions, environment | a compromised step holds a read token |
| 5 · Untrusted input | `pull_request`, approval, env vars, propose/decide AI | text stays data; the agent has no tools |
| 6 · Runners | self-hosted none; Azure private networking (optional) | fresh VMs; private reach only through a delegated subnet |
| 7 · Replay | tag rewrite, before and after the policy | the marker never prints where it matters |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | every YAML/JSON, PowerShell and Bicep file checked offline | PASS (2026-12-16; `evidence/offline-checks.txt`) |
| B | bug found offline | 3 workflows had `run: echo "New issue: …"`, invalid YAML; now `run: \|` blocks |
| C | Step 7 payload in bash | vulnerable prints `T206-42-INJECTED`; fixed prints the title as text (`evidence/local-proofs.txt`) |
| D | Step 8 agent with no token | proposes `security-exempt`; allowlist refuses it |
| E | Org policies REST schema (P29) | `require_lockfile` rule, `repository_name` targeting, confirmed in the docs 2026-12-16 |
| F | lock records setup-tool and its nested setup-node | `setup-tool@v1` and `actions/setup-node@v7` with commits; `gh actions-lock` also rewrote `actions/checkout@v7` → `@v7.0.1` |
| G | org policy by REST on a Free org | `!tj-actions/changed-files@*` stored; SHA pinning on; Require lockfile policy Active on 3 repos. A tag-pinned repo with no lock: **Startup failure** naming all three rules |
| H | token and release | fixed test job `Contents: read`, `Metadata: read`; vulnerable build write on 5 scopes; release **Waiting** for a reviewer |
| I | AI triage | vulnerable issue became `T206-AGENT-OBEYED` + `security-exempt`; fixed apply job printed `T206-LABEL-REFUSED` |
| J | tag rewrite, both phases | policy off: legacy printed the marker, sdk didn't. Policy on: legacy **startup_failure**, sdk success, no marker |
| K | actionlint 1.7.12 | flags the vulnerable `issue-triage.yml`; the fixed one passes |
| L | `verify.ps1` in the test org | all PASS (`evidence/verify-2026-12-16.txt`) |
| M | bugs found live | the `author_association` gate skipped the owner's own issues (now a repo-variable rail, facts P33); a `: ` in the marker line broke the moved action; three verify checks read the wrong place |

## 4. Decisions and limits
- [ADR-001](adr-001-lockfile-plus-policy.md): lockfile **and** policy, not SHA pins alone.
- Lockfiles cover step-level `uses:` only; reusable workflows are pinned by SHA (T2·05). They don't judge safety.
- `!` blocklist via REST and the policies API both work on a Free org (confirmed 2026-12-16).
- SHA pinning is org-wide: other labs in the same org with tag refs fail while it's on, until teardown restores the snapshot.
- Not run live: the fork PR test (second account) and Azure private networking (Team/Enterprise Cloud).
- The AI is a deterministic stand-in; no model is called.
