# T2·10 · Designing Pipeline Trust Boundaries for GitHub Actions and Azure Pipelines

**Solution report** · status: **a design, checked 2026-12-24** · nothing deployed

| | |
|---|---|
| **Company** | Northgate Rail (fictional) |
| **The problem** | a pull request on the poster site could sign in to the station gates |
| **What must stay true** | one stolen pipeline is one app; small changes stay fast; private systems stay private; the bill doesn't explode |
| **Track and tags** | Track 2 · Block B · AZ-401, GH-200 |

## 1. Five lines
| | Line | Record |
|---|---|---|
| 1 | Reviewed, or not | [ADR-001](adr-001-reviewed-or-not.md) |
| 2 | Build, or deploy | [ADR-002](adr-002-build-and-deploy-are-strangers.md) |
| 3 | Which tier | [ADR-003](adr-003-tiers-by-who-gets-hurt.md) |
| 4 | Which machine | [ADR-004](adr-004-a-clean-machine-for-every-job.md) |
| 5 | The last door | [ADR-005](adr-005-production-asks-too.md) |

## 2. Order of work
| Phase | What | Done when |
|---|---|---|
| 1 · Outside | pull requests on hosted machines, no identity | a pull request can list nothing |
| 2 · Split | build, sign and deploy in separate jobs | no job has both packages and a deploy identity |
| 3 · Tiers | an identity per app; open access off | the poster pipeline reaches only the poster site |
| 4 · Machines | private networking for tier 1; the old pool switched off | no machine survives a job |
| 5 · Last door | attestation check in production | a hand-made image doesn't start |

## 3. How it was checked
| Check | Result |
|---|---|
| Every requirement against each design | only C meets all five (README) |
| What a thief reaches, cost, approvals | a model, not a test (`evidence/design-model.txt`) |
| Three bad days | answered in `threat-notes.md`; open points are listed there |
| Vendor facts | 18 sources opened on 2026-12-24 |
| Live test | none: design only. T2·05 to T2·09 build the parts |
