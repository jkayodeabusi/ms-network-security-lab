# T2·04 · Designing a Secure DevOps Platform on GitHub Enterprise and Azure DevOps

**Solution report** · status: **a design, checked 2026-12-24** · nothing deployed

| | |
|---|---|
| **Company** | Larkfield Bank (fictional) |
| **The problem** | an auditor asks who can change the rules, who did, and how the bank would know. Nine owners on GitHub; nobody sure on Azure DevOps |
| **What must stay true** | 600 developers on GitHub; Azure DevOps still in use; 18 people with no internet; no quiet rule change; evidence in 90 days |
| **Track and tags** | Track 2 · Block A · AZ-401, GH-100 |

## 1. Five decisions
| | Decision | Record |
|---|---|---|
| 1 | GitHub Enterprise Cloud as home, a small Enterprise Server as an island, Azure DevOps shrinking | [ADR-001](adr-001-one-home-one-island.md) |
| 2 | Three organizations, split by rules | [ADR-002](adr-002-organizations-follow-rules.md) |
| 3 | Rulesets change by pull request | [ADR-003](adr-003-rulesets-by-pull-request.md) |
| 4 | Owner on request; a key behind glass | [ADR-004](adr-004-owner-on-request-break-glass.md) |
| 5 | Evidence the owners can't touch | [ADR-005](adr-005-evidence-out-of-reach.md) |

## 2. Order of work
| Phase | What | Done when |
|---|---|---|
| 1 · Home | enterprise with managed users; Azure DevOps auditing **on** | the first group signs in; the 90-day clock has something in it |
| 2 · Walls | three organizations; two apps on selected repositories | payments isn't reachable from Azure DevOps |
| 3 · Rules | ruleset files, approvals, nightly comparison | a rule changed by hand is found the next morning |
| 4 · Owners | owner on request; two safes; first test | nobody has the owner role on a normal day |
| 5 · Evidence | three log routes; four alerts | an alert reaches a person |
| 6 · Island | Enterprise Server, runners, baseline set again | the 18 work without a connection |

## 3. How it was checked
| Check | Result |
|---|---|
| Every requirement against each design | only B meets all five (README) |
| Three bad days | answered in `threat-notes.md`; open points are listed there |
| Vendor facts | 24 sources opened on 2026-12-24 |
| Live test | none: design only. T2·01 to T2·03 test the parts |
