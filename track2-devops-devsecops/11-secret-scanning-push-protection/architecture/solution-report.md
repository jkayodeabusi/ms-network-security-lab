# T2·11 · Stopping Leaked Secrets with GitHub Secret Scanning and Push Protection

**Solution report** · status: **built and checked offline 2026-12-24, not run live yet** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Marigold Pay (fictional) |
| **The problem** | a payout key in the history of a repo that just became public, and 300 alerts nobody has opened |
| **What must stay true** | no known key gets in; no alert closes before the key is dead; nobody waves their own key through |
| **Track and tags** | Track 2 · Block C · GH-500, AZ-401 |

## 1. The design
1. **Scan the history,** not only the files you see today.
2. **Rotate first.** An alert closes as "revoked" only after the old key gets a 401.
3. **Refuse the push.** A key that never gets in needs no rotation.
4. **Teach it your own format.** One `patterns.json` for the hook, the pull request and the paid custom pattern.
5. **A second person** for every bypass. Until then, a weekly look at everything that was waved through.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Find | the repo, its history, secret scanning | an alert for a key that's "deleted" |
| 2 · Kill | `rotate.ps1`, `triage.mjs` | a dead key, and a list for today |
| 3 · Refuse | push protection, `house-keys` | the push that doesn't happen |
| 4 · Break it | `break-it.ps1` | a working key behind zero open alerts |
| 5 · A second person | `secret-protection.config.json` (paid) | nobody approves themselves |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | PowerShell, YAML, JSON; actionlint | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | our own format, in real git: staged, in history, placeholders, a password with no pattern | 9 of 9 (`evidence/secrets-tests.txt`) |
| C | 300 made-up alerts, sorted | 7 for right now, 21 for today, 22 that were waved through (`evidence/triage-sample.txt`) |
| D | the whole script chain against a fake GitHub on one machine | 9 PASS, 1 INFO (`evidence/simulated-run.txt`). Not proof of how GitHub behaves |
| E | the deleted key found on the day the repo goes public | not run live yet |
| F | the refused push; the key that was waved through | not run live yet |

## 4. Decisions and limits
- [ADR-001](adr-001-second-person-for-bypass.md): the person who is blocked doesn't decide alone.
- Phase 5 needs a paid plan and has never been run.
- The best key is the one that doesn't exist: T2·03 and T2·07.
