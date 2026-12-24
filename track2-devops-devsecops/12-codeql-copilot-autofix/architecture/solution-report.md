# T2·12 · Finding Code Vulnerabilities with GitHub CodeQL and Copilot Autofix

**Solution report** · status: **run live 2026-12-24, all checks PASS** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Ellery Bay (fictional town) |
| **The problem** | SQL injection in the permit search, two years old. The only sign was a resident called O'Brien who always got an error |
| **What must stay true** | no web value becomes SQL; no fix counts without its two tests; nothing at "high" reaches `main` |
| **Track and tags** | Track 2 · Block C · GH-500, AZ-401 |

## 1. The design
1. **Follow the value.** CodeQL draws the line from the web request to the database.
2. **Teach it what it doesn't know:** one query for the in-house library, one small checker for `.sql` files.
3. **Let Autofix write the draft.** Tests judge it, a person merges it.
4. **Dismiss in public:** a reason, and a sentence somebody else can check.
5. **A gate on both severities.** *High or higher*, for every tool.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Find | `codeql.yml`, a custom query, SARIF upload | four alerts in one list |
| 2 · Fix | Autofix, `odd-names.test.js` | a fix that survives O'Brien and the attacker |
| 3 · Decide | `triage.ps1` | no open alert, and one honest dismissal |
| 4 · Keep it out | `code-scanning-gate.json` | a merge that's refused |
| 5 · Break it | `break-it.ps1` | a red check, and a merge that goes through |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | PowerShell, YAML, JSON; actionlint | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | the portal over real HTTP with a real SQL database: the hole and three fixes | 9 of 9 (`evidence/portal-tests.txt`) |
| C | the whole script chain in a test organization | 12 PASS, 1 INFO (`evidence/live/scripts.txt`) |
| D | the real CodeQL 2.27.7, eight scans: the hole, our query, three fixes, the clean-up and the new page | as designed (`evidence/codeql-local.txt`). The old cleaner **closes the alert while the attack still works** |
| E | the first scan on GitHub | four alerts from three rules, in under three minutes |
| F | what Autofix proposed, and how it did in the tests | a parameter; both tests passed, and the alert closed. Both bad fixes failed the tests, with a green CodeQL check |
| G | the wrong gate and the right gate | merged with a red check; then refused |

## 4. Decisions and limits
- [ADR-001](adr-001-tests-judge-the-fix.md): tests judge a fix, not the alert.
- The check on a pull request only counts new alerts. Look at the old alert itself, or trust your tests.
- The best control is boring: a query parameter, everywhere. Everything else is there to catch the one you forgot.
