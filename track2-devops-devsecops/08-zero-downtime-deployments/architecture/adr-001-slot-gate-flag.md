# ADR-001: A slot for the build, a gate for the decision, a flag for the audience

**Status:** accepted · **Episode:** T2·08 · **Date:** 2026-12-24

## Context
Forty deploys a day on one web app. A rollback must take seconds, and must work after a database change. Nobody can approve forty times a day.

## Options
| | A. Deploy in place, approve by hand | B. Slot traffic split only | C. Slot + gate + flag (chosen) | D. Two full environments behind a load balancer |
|---|---|---|---|---|
| Rollback | redeploy the old build | set traffic back to 0% | swap back, or flag off | switch the load balancer |
| Can you choose who sees it? | no | no, a random share (facts S8) | **yes**: groups, users, percentage | no |
| Catches a build that doesn't start | customers do | the first few customers do | staging does, before the swap | staging does |
| Extra cost | none | none | a flag store | a second environment |
| Survives a rename | no | no | only with expand and contract | only with expand and contract |

## Decision
**C.** The slot answers "does this build work?", the gate decides, and the flag answers "who gets the feature?".
Database changes only **add** in a release. Removing is a separate workflow with a person on it.
Use **D** when a whole region or network change must be reversible, not just one app.

## Consequences
- The one database must serve two versions at the same time. Every change is planned in three steps.
- Old code lives in the staging slot after a swap. `contract.yml` checks both slots before it removes anything.
- Flags need an owner and an end date, or they pile up.
- The gate is only as good as `/ready`. It must check what the build needs, not just answer.
- The warm-up setting protects swaps started outside the pipeline. The gate can't.
