# T2·20 · Designing a Code-to-Cloud Reference Architecture for Agentic DevOps on Microsoft

**Solution report** · status: **a design, checked 2026-12-25 (UTC)** · nothing deployed

| | |
|---|---|
| **Company** | Penhallow Ferries (fictional) |
| **The problem** | nineteen good pieces, and nobody can show the whole on one page. Two AI agents work in it, a third one is coming |
| **What must stay true** | one stolen identity isn't the whole company; every running thing can be traced back; an agent never says the last yes |
| **Track and tags** | Track 2 · Block D · capstone · AZ-401 |

## 1. Five decisions
| | Decision | Record |
|---|---|---|
| 1 | Six small rooms, six keys | [ADR-001](adr-001-six-small-rooms-six-keys.md) |
| 2 | Every room hands on a proof | [ADR-002](adr-002-every-room-hands-on-a-proof.md) |
| 3 | Agents ask, people decide | [ADR-003](adr-003-agents-ask-people-decide.md) |
| 4 | Two answers for every bad day | [ADR-004](adr-004-two-answers-for-every-bad-day.md) |
| 5 | The line is a circle | [ADR-005](adr-005-the-line-is-a-circle.md) |

## 2. Order of work
| Quarter | What | Done when |
|---|---|---|
| 1 · Doors | SSO, rulesets, no long-lived tokens (T2·01, 02, 03, 07) | nobody can push to main, and no pipeline has a password |
| 2 · One road | shared build, signed origin, safe release (T2·05, 06, 08, 09) | a container leads back to its commit |
| 3 · Eyes | secrets, code, packages, code to cloud, traces (T2·11 to 15, 19) | every serious finding has an owner and a date |
| 4 · Agents | walls first, then agents (T2·17, 18, 19) | an agent was tricked in a test, and nothing happened |

**Agents come last.** They're as safe as the rooms they work in. Penhallow already has two, so in quarter 1 those two go back to reading only.

## 3. What each AZ-401 area gets from this board
| Area | On the board |
|---|---|
| Processes and communications | stages 1 and 6: work item to release, four numbers |
| Source control | stage 2: rulesets, code owners, the agent's own branch |
| Build and release pipelines | stages 3 and 4: shared templates, environments, safe release, packages |
| Security and compliance | the six identities, the scans, the signed origin |
| Instrumentation | stages 5 and 6: traces, alerts, queries, agents that investigate |

## 4. How it was checked
| Check | Result |
|---|---|
| Three designs, 13 bad days, one control removed at a time | a model, not a test (`evidence/design-model.txt`) |
| Six rules on the chosen design, and on three "small" changes | none broken; then 2, 3 and 1 broken, as expected |
| Three bad days | answered in `threat-notes.md`, with what's still open |
| Live test | none here. Each piece was tested in its own episode, and says so |

**We never ran all nineteen pieces together in one company.** That's what the order of work is for.
