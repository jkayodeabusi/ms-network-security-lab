# T2·08 · Zero-Downtime Azure App Deployments with Slots, Feature Flags and Release Gates

**Solution report** · status: **run live 2026-12-24: all checks PASS, Azure torn down** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Tiffin Lane (fictional) |
| **The problem** | a column rename and a broken build took checkout down for 50 minutes, and the rollback didn't help |
| **What must stay true** | no failed customer request during a release; rollback in seconds, also after a database change; no human approval per deploy |
| **Track and tags** | Track 2 · Block B · AZ-401 |

## 1. The design
1. **Two slots.** The new build warms up in staging. The old one stays there after the swap.
2. **Two checks.** The pipeline's gate asks staging, and App Service only accepts a `200` from `/ready`.
3. **Expand and contract.** A release only adds to the database. Removing is separate, later and approved.
4. **A flag** decides who sees the feature, and turns it off without a deploy.
5. **A deployment stack** owns the resources. Nobody deletes one by hand.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · The stage | app, slot, warm-up settings, stack | a place to fail that isn't production |
| 2 · The gate | `gate.mjs`, `gate.json` | a yes or no from numbers |
| 3 · The release | `release.yml` | database, staging, gate, swap, watch |
| 4 · The audience | App Configuration, `rollout.yml` | staff, 5%, 50%, off |
| 5 · Break it | `break-it.ps1` | one setting lets a broken build through |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | Bicep, PowerShell, YAML, JSON; actionlint | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | migration orders, real SQL | 6 of 6 as expected: a rename has no safe order (`evidence/migration-order.txt`) |
| C | the real app and gate, on one machine | 9 of 9 (`evidence/app-and-gate.txt`) |
| D | version 2 without its column | PASS: the gate stopped it, production stayed on version 1 (`evidence/releases.txt`) |
| E | the right order, customers counted during the swap | 259 requests, 0 failed (`evidence/releases.txt`) |
| F | 5%, 50%, off; early contract refused; delete denied | 21, 188 and 0 of 400, exactly as computed; both refused (`evidence/releases.txt`) |
| G | the warm-up setting removed and restored | 500 in production, then the same swap refused in 66 s (`evidence/break-it.txt`) |

## 4. Decisions and limits
- [ADR-001](adr-001-slot-gate-flag.md): a slot for the build, a gate for the decision, a flag for the audience.
- The database in Azure is a stand-in (a list of columns). The SQL runs in `tests/`.
- Deny settings here stop deletes, not changes.
- One plan instance, so App Service's health check can't take a bad instance out.
