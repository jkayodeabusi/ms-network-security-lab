# T2·15 · Evidence

Real output only, dated inside each file or here.

| File | What | Status |
|---|---|---|
| `lab-tests.txt` | 11 tests; the ranking of the **made-up** 12,000 alerts | 2026-12-24 |
| `offline-checks.txt` | PowerShell, YAML, JSON, actionlint, Bicep | 2026-12-24 |
| `codeql-local.txt` | CodeQL 2.27.7 on our own machine: today 3, after the fix 2 | 2026-12-24 |
| `live/deploy-first-try.txt`, `deploy.txt` | step 1. The first try stopped at a build that failed. The last one was stopped by us while it waited for a scan that never came (README, "What the live run taught us") | live |
| `live/hole-open.txt` | the public site gives away its made-up viewers | live |
| `live/connect-before.txt`, `connect-plan-first-answer.txt`, `connect-plan.txt`, `connect-after.txt` | step 2: before, what Azure switched on by itself, after our correction, and the connector | live |
| `live/map.txt`, `alerts-first.json`, `running.json` | steps 3 and 4 | live |
| `live/infra-pr.txt`, `infra.json` | step 6: four new findings | live |
| `live/break-open.txt`, `break-restore.txt` | step 7 | live |
| `live/defender-results.txt` | risk levels, attack paths and Cloud Security Explorer, with the hole still open | 2026-12-27 |
| `live/fix.txt`, `autofix-diff.txt`, `hole-closed.txt` | step 5: the draft, the merge, and the same search again | 2026-12-27 |
| `live/map-after.txt`, `verify.txt` | the new order, and 12 PASS, 0 FAIL | 2026-12-27 |
| `live/teardown.txt` | the teardown, the six roles, and the read-back | 2026-12-27 |

Names, emails, IDs, the registry and org names are replaced with `<placeholders>`.
