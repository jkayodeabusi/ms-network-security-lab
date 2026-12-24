# T2·13 · Evidence

Real output only, dated inside each file or here.

| File | What | Status |
|---|---|---|
| `offline-checks.txt` | PowerShell, YAML and JSON parsed; actionlint | 2026-12-24 |
| `lab-tests.txt` | 11 tests, and the order of the alerts before and after the update | 2026-12-24 |
| `snapshot-before.json`, `snapshot-after.json` | Dependabot's real alerts, 333 and 5, shortened to the fields we use | live, 2026-12-24 |
| `snapshot-agent.json` | our own match for the assistant's package (`tools/predict.mjs`) | 2026-12-24 |
| `snapshot-kev.json` | the two entries of CISA's catalog that touch this lab | version 2026.12.23 |
| `live/scripts.txt` | the output of `deploy.ps1` and `gate.ps1` | live |
| `live/break-it-and-verify.txt` | break-it, restore, and `verify.ps1`: 12 PASS, 2 INFO | live |
| `live/review-*.txt` | what the review action wrote: Dependabot's update, our update, two newcomers, the green check | live |
| `live/order.json`, `licences.json`, `update.json`, `newcomers.json`, `dependabot.json`, `break-it-*.json` | the state files | live |
| `live/ruleset.json`, `repo-security.json`, `security-updates.json`, `private-reporting.json` | the settings, read back | live |
| `live/pull-requests.txt`, `workflow-runs.txt`, `teardown.txt` | everything that happened, and the archive | live |

Names, emails, IDs and org names are replaced with `<placeholders>`.
