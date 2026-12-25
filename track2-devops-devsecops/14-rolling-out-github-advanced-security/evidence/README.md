# T2·14 · Evidence

Real output only, dated inside each file or here.

| File | What | Status |
|---|---|---|
| `offline-checks.txt` | PowerShell, YAML and JSON parsed; actionlint | 2026-12-24 |
| `lab-tests.txt` | 10 tests; the waves and the campaign plan for the **made-up** 1,400 repos | 2026-12-24 |
| `codeql-local.txt` | CodeQL 2.27.7 on our own machine: today 8, fixed 4, with a new hole 9, and the blind spot | 2026-12-24 |
| `live/deploy.txt`, `scan.txt`, `campaign.txt`, `merge.txt`, `repair.txt`, `gate.txt` | the scripts, step by step | live |
| `live/deploy-first-try.txt`, `scan-first-try.txt` | our mistakes: a paid-plan switch (HTTP 400), and a scan that saw 1 hole of 8 | live |
| `live/autofix-*.diff` | the four drafts, exactly as Copilot Autofix wrote them | live |
| `live/break-open.txt`, `break-restore.txt` | the helper: 4 closed, then 4 refused | live |
| `live/verify.txt`, `paid.txt`, `teardown.txt` | 14 PASS, 1 INFO, 1 SKIP; the paid request, not sent; the end | live |
| `live/configurations.json`, `gate.json`, `repos.txt` | the settings, read back from GitHub before the teardown | live |
| `live/*.json` (the others) | the state files: alerts before, after, open and restored | live |

Names, emails, IDs and org names are replaced with `<placeholders>`.
