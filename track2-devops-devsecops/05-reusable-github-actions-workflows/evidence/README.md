# T2·05 · Evidence

Real output only, each file dated inside. Nothing here is edited by hand.

| File | What | Status |
|---|---|---|
| `offline-checks.txt` | demo service tests (Node), every YAML/JSON file parsed, every PowerShell file parsed by Windows PowerShell 5.1 | done 2026-12-16 |
| `actionlint.txt` | actionlint 1.7.12 on every workflow: only the merge-key test file is flagged (`<<` not supported), which is the evidence for facts A14 | done 2026-12-16 |
| `verify-2026-12-16.txt` | `verify.ps1` in the test org: every check PASS | done 2026-12-16 |
| `drift-2026-12-16.csv` | `drift-report.ps1`: legacy-cart flagged RETIRED macos-14, DEPRECATED ubuntu-22.04, FLOATING ubuntu-latest, write-all | done 2026-12-16 |
| `merge-key-2026-12-16.txt` | the `<<:` test: GitHub refused the workflow file (merge keys not supported) | done 2026-12-16 |
| `break-it-2026-12-16.txt` | `break-it.ps1` then `-Restore`: orders-api on @main startup failure (with the annotation), payments-api on @v1 success | done 2026-12-16 |
| `azure-pipelines-2026-12-27.txt` | step 11 live: the good pipeline passes, two bypasses refused, the third allowed by the template's own switch | done 2026-12-27 |
| `azure-pipelines-first-try.txt` | the check with the wrong repo name refuses everything (our notes around the real output) | done 2026-12-27 |

**Found by the offline check (2026-12-16):** `break-it.ps1` failed to parse in Windows PowerShell 5.1. The file was
UTF-8 without a BOM, so 5.1 read it as Windows-1252, and the last byte of `→` (0x92) became a curly quote, which
PowerShell treats as a string delimiter. Every `.ps1`/`.psd1` in Track 2 is now saved as UTF-8 **with** BOM.

The scripts write to `state/` (git-ignored). Copy a file here only after checking it holds no account names, tokens or
emails you don't want public. Run URLs in a public test org are fine.
