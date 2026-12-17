# T2·06 · Evidence

Real output only, each file dated inside. Nothing here is edited by hand.

| File | What | Status |
|---|---|---|
| `offline-checks.txt` | every YAML/JSON file parsed, every PowerShell file parsed by Windows PowerShell 5.1, `bicep build` | done 2026-12-16 |
| `actionlint.txt` | actionlint 1.7.12 on every workflow: flags the vulnerable `issue-triage.yml` (untrusted title in an inline script), passes the fixed one | done 2026-12-16 |
| `local-proofs.txt` | Step 7 payload run both ways in bash; Step 8 agent + allowlist with no token | done 2026-12-16 |
| `verify-2026-12-16.txt` | `verify.ps1` after the full run in a test org (Free plan): **all checks PASS**, attacks reproduced as INFO | done 2026-12-16 |
| `audit-pins-2026-12-16.txt` / `.csv` | `audit-pins.ps1`: 23 `uses:` lines, 16 movable refs not covered by a lockfile | done 2026-12-16 |
| `attack-sim-2026-12-16.txt` | the two issues (shell payload, agent instructions) and the build dispatch, in both repos | done 2026-12-16 |
| `apply-org-policy-2026-12-16.txt` | org settings applied by REST, incl. the `!` block entry and policy id | done 2026-12-16 |
| `break-it-policy-off-2026-12-16.txt` | tag moved; legacy ran the marker, sdk (lockfile) didn't | done 2026-12-16 |
| `break-it-policy-on-2026-12-16.txt` | same tag, policy on: legacy **startup_failure**, sdk success, no marker | done 2026-12-16 |
| `break-it-2026-12-16.json` | both phases, machine-readable | done 2026-12-16 |
| `break-it-restore-2026-12-16.txt` | `v1` back on the original commit, `rewrite` branch deleted | done 2026-12-16 |
| `teardown-2026-12-16.txt` | `teardown.ps1 -KeepRepos`: policy deleted, org settings restored from the snapshot and read back; T2·05's CI green again | done 2026-12-16 |

The org name is replaced with `<test-org>` and local paths with `<repo>`. Run IDs are left in: they only resolve in the
test org.

**Found by the live run (2026-12-16), all fixed before the PASS:**
- The triage jobs' first safety rail (an `author_association` OWNER/MEMBER gate) **skipped** issues from the org owner,
  whose membership is private. Now `github.event.sender.login == vars.LAB_TRIGGER_USER`, set by `deploy.ps1` (facts P33).
- The first tag rewrite wrote `run: echo "TAG-REWRITTEN-MARKER: …"`, invalid YAML (a `: ` in a plain value), so the
  legacy caller failed for the wrong reason. The marker line no longer has a `: `.
- `verify.ps1`: the policies list endpoint has no `rules` (it now GETs the single policy), a comment fooled the
  pr-ci check, and logs are read per finished job (a run that waits on a reviewer has no run-level log).
- Windows PowerShell 5.1: gh's stderr turned into terminating errors (`Invoke-Native` in `_common/GitHubLab.ps1`), and
  non-ASCII text sent as JSON became `?` (now `\uXXXX`-escaped).

**Found by the offline check (2026-12-16):** three workflow files had `run: echo "New issue: …"` as a plain YAML value.
A `: ` inside a plain value isn't valid YAML, so GitHub would have refused the files. They now use `run: |` blocks.

The scripts write to `state/` (git-ignored). Copy a file here only after checking it holds no account names, tokens or
emails you don't want public.
