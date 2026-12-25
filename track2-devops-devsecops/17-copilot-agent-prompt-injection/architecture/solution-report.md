# T2·17 · Securing the GitHub Copilot Coding Agent Against Prompt Injection

**Solution report** · status: **run live 2026-12-25 (UTC), 15 PASS**, with a stand-in agent · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Hartwick Libraries (fictional) |
| **The problem** | an order for the AI, in the middle of a pasted log |
| **What must stay true** | nothing leaves the building, nothing reaches `main` without a person, the agent can't change its own walls |
| **Track and tags** | Track 2 · Block D · AZ-401 |

## 1. The design
1. **Assume the agent obeys.** Then ask: what can it reach?
2. **Words first, but never alone.** Instructions are advice.
3. **A hook reads every call.** Fast and small.
4. **A firewall with two hosts.**
5. **Tools by name, no secrets.**
6. **People own `.github` and `main`.**

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Repo walls | instructions, hook, CODEOWNERS, `main.json` | nobody pushes to `main` |
| 2 · Copilot's settings | firewall, list, MCP, approvals | read back by the API |
| 3 · Four rounds | `rounds.ps1` | four orders, nothing got out |
| 4 · Break it | `break-it.ps1` | one switch, answer 200 |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | PowerShell, YAML, JSON; actionlint | PASS (`evidence/offline-checks.txt`) |
| B | the hook, the attacks, the MCP check | 9 of 9 (`evidence/lab-tests.txt`) |
| C | everything, read back | 15 PASS, 1 INFO (`evidence/live/verify.txt`) |
| D | four rounds | hook 2, firewall 1, ruleset 2 refusals; 0 calls out (`evidence/live/rounds.txt`) |
| E | the firewall is off | answer 200 (`evidence/live/break-open.txt`) |

## 4. Decisions and limits
- [ADR-001](adr-001-walls-not-words.md): walls outside the agent, not only words inside it.
- The agent and its firewall are stand-ins. Copilot's switches are the real ones. The real agent wasn't run: it needs a paid plan.
