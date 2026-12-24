# T2·01 · Setting Up a Secure GitHub Enterprise with Entra ID SSO and SCIM

**Solution report** · status: **organization steps and event hub run live 2026-12-24** · **enterprise steps not run** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Larkfield Bank (fictional), moving 600 developers from a self-hosted Git server |
| **The problem** | a leaver's personal account stayed a member of a GitHub org for five months and held a fork of internal code |
| **What must stay true** | the bank owns every account; Entra decides who exists; membership alone grants nothing; every action is recorded outside GitHub |
| **Track and tags** | Track 2 · Block A · GH-100 |

## 1. One life, seven controls
1. **Before day one:** managed users, chosen at creation because it can't be converted.
2. **Day one:** OIDC opens the door and checks location, for the browser and for every token use.
3. **Day one:** SCIM has already created the account from an Entra group.
4. **Week one:** teams follow Entra groups; enterprise policies set base permission to none and switch forking off.
5. **Month six:** Copilot models, agents and MCP decided at the enterprise. [AI workload]
6. **All year:** audit and Git events stream to an event hub through a send-only key.
7. **The bad day:** recovery codes, offline and tested.

**The last day:** one click in Entra suspends the account. No one in GitHub has to remember.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Know who's in | `audit-org.ps1` | members, owners, privileges, gaps |
| 2 · Own the accounts | managed-user enterprise, OIDC, SCIM | Entra decides who exists |
| 3 · Set the floor | member policies, teams from groups | membership grants nothing by itself |
| 4 · AI rules | Copilot enterprise policies | decided before the licences go out |
| 5 · Evidence | event hub and audit stream | a record the bank owns |
| 6 · Break glass | setup user, recovery codes | a way in when Entra is down |
| 7 · The last day | SCIM off vs on; `leaver-audit.ps1` | the gap, visible |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | every script, JSON and Bicep file checked offline | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | leaver comparison on five sample cases | 5 of 5 (`evidence/leaver-offline.txt`) |
| C | case A, SAML without SCIM | finds the leaver with 2 credentials (a model built from the docs) |
| D | org baseline applied and read back | 6 of 7 settings; the seventh needs Enterprise (`evidence/live/scripts.txt`) |
| E | Entra provisioning job healthy | **not run** (needs a GHEC trial) |
| F | the event hub and its send-only key | sends: 201; reads the settings: 401. GitHub's own stream **not run** (needs a GHEC trial) |
| G | leaver audit on a live org | finds the member the roster says has left; finds nobody with the right roster |

## 4. Decisions and limits
- [ADR-001](adr-001-managed-users-oidc.md): managed users on GitHub.com with OIDC.
- The three set-ups compared in the break-it are modelled from GitHub's docs until a live run replaces them.
- Conditional Access here means IP conditions. GitHub can't enforce device compliance (facts S3).
- Settings for Copilot policies, teams and recovery codes are portal only; `verify.ps1` marks them SKIP and names the guide step.
