# T2·03 · Evidence

Real output only, dated inside each file.

| File | What | Status |
|---|---|---|
| `offline-checks.txt` | PowerShell, YAML and JSON parsed; actionlint | done 2026-12-24 |
| `policy-match.txt` | `tests/policy-match.mjs`: which runs the policy trusts (a model) | done 2026-12-24 |
| `prove-app.json` | the trusted workflow and its untrusted copy, in a test org | done 2026-12-24 |
| `verify.txt` | settings read back: 13 checks PASS, Azure DevOps INFO | done 2026-12-24 |
| `leak-Allowed.json`, `leak-Restricted.json` | a throwaway classic token: 200/200, then 403/403 with GitHub's reason. Two tokens with the same scope were used, one per phase | done 2026-12-24 |
| teardown | not needed: the repos and the app cost nothing, so they stay | kept 2026-12-24 |
| `live/convert.txt` | back to the secret, then converted, in a test Azure DevOps project | live, 2026-12-24 |
| `live/convert-first-try.txt` | the first try: accepted, but the list still said SECRET | live |
| `live/pipeline-sign-in.txt`, `live/pipeline-run-3.txt` | the same pipeline before and after | live |

Files are copied here from `state/` only after checking for names, emails, IDs, client IDs and the org name.
