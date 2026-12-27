# T2·15 · Prioritising Code-to-Cloud Risk with Microsoft Defender for Cloud DevOps Security

**Solution report** · status: **run live 2026-12-24 and 2026-12-27** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Quillon Play (fictional) |
| **The problem** | 12,000 alerts, sorted by severity. The one on the public site is number 4,850 |
| **What must stay true** | the exposed hole goes first; what we don't know is visible; the developer sees the reason |
| **Track and tags** | Track 2 · Block C · AZ-401 |

## 1. The design
1. **Every image carries its address.** Repo and commit, written by the build.
2. **Four questions, in this order.** Does it run? Is it on the internet? Is it next to viewer data? How bad is the bug?
3. **"Not connected" is an answer.**
4. **The reason travels with the alert**, to the repo's owner.
5. **AI writes the draft.** A test and a person decide.
6. **Infrastructure is scanned on the pull request**, before it exists.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Ship | `ship.yml`, `bicep/` | two running apps with an address |
| 2 · Connect | `connect.ps1`, the connector | 3 repos in Defender for Cloud |
| 3 · Rank | `map.ps1`, `rank.mjs` | number 3 becomes number 1 |
| 4 · Fix | `fix.ps1`, `infra-pr.ps1` | number one fixed, and the fixed image runs; 4 findings before the merge |
| 5 · Break it | `break-it.ps1` | 0 on the internet, and the hole still open |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | The holes, the fix, the ranking | 11 of 11 tests |
| B | CodeQL on our own machine | 3 today, 2 after the fix |
| C | The public search box, live | two made-up viewers came out |
| D | The map, live | one app on the internet, one inside, one repo nowhere |
| E | The infrastructure pull request, live | 4 new findings, closed |
| F | One repo not connected, live | 0 on the internet, as far as we know |
| G | Defender's own mapping and risk level | 4 of 4 images linked to their repo; the public hole rated **Low** |
| H | The fix, live | Autofix's draft, test and CodeQL green; the same search gives away nothing |
| I | `verify.ps1`, live | 12 PASS, 0 FAIL |

## 4. Decisions and limits
- [ADR-001](adr-001-where-it-runs.md) · [threat notes](threat-notes.md) · [diagram](diagram.md)
- The 900 repos and 12,000 alerts are made up. Three repos and two apps are real.
- The order is ours. Defender's uses more signals.
