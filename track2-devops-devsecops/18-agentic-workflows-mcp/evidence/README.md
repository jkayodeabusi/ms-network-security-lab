# T2·18 · Evidence

Real output only.

| File | What | Status |
|---|---|---|
| `offline-checks.txt` | PowerShell, YAML and JSON parsed; actionlint | 2026-12-25 (UTC) |
| `lab-tests.txt` | 6 tests; the fix against its new test | 2026-12-25 |
| `live/deploy.txt`, `triage.json` | four reports, sorted by the **stand-in** | live |
| `live/mcp.txt`, `mcp.json` | the tool lists of the two real MCP servers | live |
| `live/break-open.txt`, `flow-open.txt`, `verify-open.txt`, `break-restore.txt` | one word, the closed report, 2 FAIL, restored | live |
| `live/fix.txt`, `flow-data.json` | work item, pull request, deployment record, and the times | live |
| `live/verify.txt`, `teardown.txt` | 14 PASS, 1 INFO; the triage is off | live |
| `compiled/compile.txt`, `triage.lock.yml` | the real workflow, compiled with gh-aw v1.4.8, and four unsafe versions | 2026-12-27 |
| `compiled/first-try.txt` | our first version, refused | 2026-12-27 |

Names and org names are replaced with `<placeholders>`. Not here: a run with a real AI engine.

`fix.txt` is put together from two runs: the first stopped after the pull request was opened (a bug in our helper, and a test that found a mistake in our own first fix). The second finished.
