# ADR-001: Eligible PIM assignments instead of standing admin roles

**Status:** accepted · **Episode:** T1·02 · **Date:** 2026-12-16

## Context
Kestrel Pay has fourteen permanent Global Administrators and a contractor with standing Owner on production. The auditor's requirement: *every admin right must expire on its own, and every use must be visible.* Kestrel Pay must not lock itself out on the way there.

## Options
| | A. Fewer standing admins | B. Eligible assignments in PIM (chosen) | C. Eligible + removing break-glass too |
|---|---|---|---|
| What a stolen session gets | a smaller list, still active | nothing until an approved activation | nothing |
| Visible use | audit log only | activation request, reason, approver, timeline | same as B |
| Time limit | none | ≤ 2 h activation; eligibility expires (180 days; contractor on 2027-03-31) | same as B |
| Lock-out risk | low | low: break-glass stays active and excluded | **high**: no way back if PIM or CA breaks |
| Licence | none extra | Entra ID P2 (or Governance) | same as B |

## Decision
**B.** A still leaves a list of people whose stolen sessions are immediately Global Admin. C removes the safety net. B keeps two watched break-glass accounts as the only standing Global Admins, and makes everyone else eligible behind approval, a fresh phishing-resistant sign-in (context c1) and a 2-hour limit.

## Consequences
- Admin work now needs a few minutes' notice and an awake approver. Two approver groups in different time zones keep the gate closed without blocking work at 3 a.m.
- Break-glass sign-ins must be rare and loud: the alert fires on every one.
- Eligibility expires, so access reviews become routine instead of an audit-season scramble.
- A delete lock is still needed for production. Owner can remove a lock, and PIM decides who is Owner and when.
