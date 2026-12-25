# T2·19 · AI-Assisted Incident Response on Azure with Application Insights and SRE Agent

**Solution report** · status: **run live 2026-12-25 (UTC), 12 PASS**, with a stand-in for the AI · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Velvet Row (fictional) |
| **The problem** | a new release makes the shop slow, and a helper wants to restart the wrong service |
| **What must stay true** | somebody knows within minutes; nothing gets restarted without a reason; a held seat stays held |
| **Track and tags** | Track 2 · Block D · AZ-401 |

## 1. The design
1. **The alert measures what a visitor feels**, not a processor.
2. **Every trace carries the release.** So "what changed?" is one query.
3. **Five questions, always in the same order**, in files next to the code.
4. **The responder proposes. A person decides.**
5. **The fix is a pull request** that names the incident, with a test for the real cause.
6. **The pipeline has an alarm, too.**

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · See | traces, alert, workbook | slow, and since when |
| 2 · Ask | five queries, the responder | a proposal, and a person's no |
| 3 · Repair | pull request, test, deploy | fast again |
| 4 · Break it | `break-it.ps1` | one word, twelve lost seats |
| 5 · Read back | `verify.ps1`, `report.ps1` | the night in numbers |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | PowerShell, YAML, JSON, Bicep; actionlint | PASS (`evidence/offline-checks.txt`) |
| B | shop, seats, responder, pipeline health | 7 of 7, and the repo's own test (`evidence/lab-tests.txt`) |
| C | the default sampling | about 1 page in 13 was kept (`evidence/live/first-try.txt`) |
| D | review mode | proposal, a no, 12 seats still held (`evidence/live/respond.txt`) |
| E | autonomous | 12 → 0 held seats, p95 890 → 892 ms (`evidence/live/break-open.txt`) |
| F | release 3 | p95 913 → 69 ms, the alert closed itself after 18 minutes (`evidence/live/report.txt`) |
| G | everything, read back | 12 PASS (`evidence/live/verify.txt`) |

## 4. Decisions and limits
- [ADR-001](adr-001-review-first.md): the responder proposes, a person restarts.
- The responder is a stand-in. Azure SRE Agent and the Observability Agent weren't run.
- The minutes between the steps include our own waiting.
