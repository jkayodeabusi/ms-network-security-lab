# T2·14 · Rolling Out GitHub Advanced Security Across 1,400 Repositories

**Solution report** · status: **run live 2026-12-24, 14 PASS** (six repos) · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Brackenfold Hotels (fictional) |
| **The problem** | 1,400 repos, every scanner on at once, 3,000 tickets, and most of them closed as "won't fix" |
| **What must stay true** | no new secrets, no new high alerts; old ones get fixed, not closed; teams keep delivering |
| **Track and tags** | Track 2 · Block C · GH-500 |

## 1. The design
1. **Prevention for everybody, on day one.** One enforced configuration. No old alerts from scanning yet.
2. **Scanning in waves.** Twenty repos from twenty teams, then 200 at a time.
3. **One class at a time.** An owner, a guide, a test and a date.
4. **AI writes the drafts.** The test and CodeQL judge them, and a person reads them.
5. **A gate for new alerts only.** Old ones never stop a release.
6. **Nobody closes an alert alone.**

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Prevent | `waves.mjs`, `1-prevent.json`, the role | six repos, enforced |
| 2 · Scan | `2-scan.json` | 8 alerts in 3 classes |
| 3 · Campaign | `GUIDE.md`, one test, `campaign.ps1` | 4 of 4 fixed, none dismissed |
| 4 · Gate | `new-alerts-gate.json` | a normal change gets in, a new hole doesn't |
| 5 · Break it | `break-it.ps1` | 0 open, 0 fixed |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | PowerShell, YAML, JSON; actionlint | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | the holes, the fix, the waves, the campaign plan | 10 of 10 (`evidence/lab-tests.txt`) |
| C | the whole script chain in a test organization | 14 PASS, 1 INFO, 1 SKIP (`evidence/live/verify.txt`) |
| D | CodeQL on our own machine, four states | 8, 4 and 9 alerts, and one blind spot (`evidence/codeql-local.txt`) |
| E | four Autofix drafts | 4 pass the test, 2 pass CodeQL (`evidence/live/campaign.txt`) |
| F | the helper bot | 4 closed with the line off, 4 refused with it on (`evidence/live/break-*.txt`) |

## 4. Decisions and limits
- [ADR-001](adr-001-prevent-first.md): prevention first, scans in waves, one class at a time.
- The 1,400 repos and 3,000 alerts are made-up sample data. Six repos ran live.
- GitHub's own campaigns, security overview and org-wide rulesets need a paid plan. We didn't run them.
