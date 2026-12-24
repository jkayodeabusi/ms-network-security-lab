# T2·13 · Securing Open Source Dependencies with Dependabot and Dependency Review

**Solution report** · status: **run live 2026-12-24, 12 PASS** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Larkmoor Freight (fictional) |
| **The problem** | 333 alerts, read from the newest down. The one that attackers use is number 331 |
| **What must stay true** | exploited holes first; nothing new at "high" or above; no licence that legal hasn't seen |
| **Track and tags** | Track 2 · Block C · GH-500 |

## 1. The design
1. **Know what you ship.** The dependency graph sees 681 packages. The team chose 21.
2. **Sort by danger, not by date.** CISA's list first, then EPSS.
3. **Update in groups.** One pull request for many packages, and a waiting time for brand-new versions.
4. **One gate for everybody:** people, Dependabot and AI assistants.
5. **A private door** for people who find something.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · See | alerts, dependency graph | 333 alerts |
| 2 · Order | `rank.mjs`, SBOM, `licences.mjs` | 10 for today, and one licence question |
| 3 · Gate | `dependency-review.yml`, `dependency-gate.json` | a required check |
| 4 · Update | `dependabot.yml`, exceptions | 5 alerts left |
| 5 · Break it | `break-it.ps1` | a green check that says nothing |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | PowerShell, YAML, JSON; actionlint | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | the order, the licences, the updates: real advisory data | 11 of 11 (`evidence/lab-tests.txt`) |
| C | the whole script chain in a test organization | 12 PASS, 2 INFO (`evidence/live/break-it-and-verify.txt`) |
| D | Dependabot's own count and order | 333 alerts; number 331 by date, 181 by severity, 2 by EPSS and in GitHub's default order |
| E | the review action | refused our update (two licences), the two newcomers, and Dependabot's own update (a critical hole in a new version) |
| F | `warn-only`, and the right rules | twice: green and merged, then refused |

## 4. Decisions and limits
- [ADR-001](adr-001-exploited-first.md): exploited first, then likely, then severe.
- The counts are from 2026-12-24. New advisories arrive every day.
- The app itself wasn't tested with the new versions.
