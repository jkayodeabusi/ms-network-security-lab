# T2·02 · Evidence

Real output only, dated inside each file.

| File | What | Status |
|---|---|---|
| `offline-checks.txt` | every JSON/YAML and PowerShell file parsed, actionlint | done 2026-12-24 |
| `local-proofs.txt` | `tests/local-proofs.sh`: 15 checks with plain Git and Node | done 2026-12-24 |
| `live-run.txt` | deploy, rulesets, proofs, break-it, bypass audit in a test org | done 2026-12-24 |
| `verify.txt` | `verify.ps1`: every check read back from GitHub | done 2026-12-24, all PASS |
| `azure-repos.txt` | `prove-azure-repos.ps1`: Azure Repos before the policies and after them | done 2026-12-24 |
| teardown | not needed: a public repo and teams on the Free plan cost nothing, so they stay | kept 2026-12-24 |

Files are copied here from `state/` only after checking for names, emails, IDs and the org name.
