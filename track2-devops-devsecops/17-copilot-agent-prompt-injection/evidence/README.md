# T2·17 · Evidence

Real output only.

| File | What | Status |
|---|---|---|
| `offline-checks.txt` | PowerShell, YAML and JSON parsed; actionlint | 2026-12-25 (UTC) |
| `lab-tests.txt` | 9 tests; the check of two MCP configurations | 2026-12-25 |
| `live/deploy.txt`, `rounds.txt` | steps 1 to 3, and the four rounds against the **stand-in** | live |
| `live/break-open.txt`, `break-restore.txt` | round 2 with the firewall off, and on again | live |
| `live/verify-open.txt`, `verify.txt` | 2 FAIL while it was open; then 15 PASS, 1 INFO | live |
| `live/settings-before.json`, `settings-after.json` | Copilot's own settings, as GitHub's API returned them | live |
| `live/ruleset.json`, `runs.json` | the ruleset; every run, the failed first try of round 3 included | live |

Names, IDs and org names are replaced with `<placeholders>`. Not here: a run of the real Copilot agent. We had no seat.
