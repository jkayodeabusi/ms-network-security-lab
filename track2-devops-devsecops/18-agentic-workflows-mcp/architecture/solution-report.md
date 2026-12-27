# T2·18 · Building Safe AI Automation with GitHub Agentic Workflows and MCP

**Solution report** · status: **run live 2026-12-25 (UTC), 14 PASS**, with a stand-in for the AI · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Pellwood Locks (fictional) |
| **The problem** | a robot sorts 400 reports a week, and one of them gives it an order |
| **What must stay true** | no report disappears without a person; every fix can be followed from report to production |
| **Track and tags** | Track 2 · Block D · AZ-401 |

## 1. The design
1. **The AI reads. It never writes.** It hands over a list of wishes.
2. **A second job checks the list** against rules in the same file.
3. **Closing isn't on the list.**
4. **A refused wish calls a person.**
5. **Tools are read-only**, one toolset at a time.
6. **One chain:** report, work item, pull request, deployment.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · The rules | `triage.md`, labels | the AI's job on one page |
| 2 · The night | four reports, two jobs | sorted; two calls for a person |
| 3 · The tools | two MCP configurations | 45 → 7 |
| 4 · Break it | `break-it.ps1` | one word, a lost report |
| 5 · The fix | `fix.ps1`, `flow.mjs` | the chain, and its times |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | PowerShell, YAML, JSON; actionlint | PASS (`evidence/offline-checks.txt`) |
| B | gate, stand-in, flow report | 6 of 6 (`evidence/lab-tests.txt`) |
| C | four reports | 2 sorted, 2 with `needs-human`, 0 closed (`evidence/live/deploy.txt`) |
| D | tools on offer | GitHub 11 → 6, Azure DevOps 45 → 13 → 7 (`evidence/live/mcp.txt`) |
| E | `issues: write` | the security report was closed (`evidence/live/break-open.txt`) |
| F | the fix | work item 1 → pull request 5 → deployed (`evidence/live/fix.txt`) |
| H | `triage.md`, compiled for real | 5 jobs; the one with the AI can only read (`evidence/compiled/`) |
| G | everything, read back | 14 PASS, 1 INFO (`evidence/live/verify.txt`) |

## 4. Decisions and limits
- [ADR-001](adr-001-wishes-not-rights.md): the AI gets wishes, not rights.
- The AI and the gate are stand-ins. `triage.md` compiles (gh-aw v1.4.8), but no AI has run it.
- `AB#1` is text until the Azure Boards app is installed. The deployment is a record.
