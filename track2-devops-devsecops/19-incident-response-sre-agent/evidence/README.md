# T2·19 · Evidence

Real output only.

| File | What | Status |
|---|---|---|
| `offline-checks.txt` | PowerShell, YAML, JSON and Bicep parsed; actionlint | 2026-12-25 (UTC) |
| `lab-tests.txt` | 7 lab tests, and the repo's own test | 2026-12-25 |
| `live/first-try.txt` | what went wrong on the first try: sampling, our own push, the silent bell | live |
| `live/deploy.txt`, `release-2.txt` | three services, release 1, then release 2 | live |
| `live/look.txt`, `kql-*.json` | the five questions, and the raw rows | live |
| `live/respond.txt` | the alert, the **stand-in's** proposal, a person's no | live |
| `live/break-open.txt`, `break-restore.txt` | one word, twelve lost seats, restored | live |
| `live/release-3.txt`, `alarm.txt`, `report.txt` | the fix, the night in numbers, the pipeline's alarm | live |
| `live/verify.txt`, `teardown.txt` | everything, read back; then deleted | live |

Names and org names are replaced with `<placeholders>`. Not here: any output of Azure SRE Agent or the Observability Agent. We didn't run them.

The first alert (04:11 UTC) was still open, so the rule stayed silent for the second incident. We deleted it and created it again with the same name (04:30): still silent. A copy with a new name, `second-alert-t219-shop-slow` (04:38), fired at its first check (04:44). After the fix, the recreated rule closed the first alert, so it had kept the old state. The time until the alert is therefore not a result.
