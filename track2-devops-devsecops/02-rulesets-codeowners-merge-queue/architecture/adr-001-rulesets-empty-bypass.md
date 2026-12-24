# ADR-001: Rulesets as JSON, with an empty bypass list

**Status:** accepted · **Episode:** T2·02 · **Date:** 2026-12-24

## Context
One forced push removed a security fix from Tillbridge's `main`. Admins ask to keep a way in for emergencies.

## Options
| | A. Classic branch protection | B. Rulesets, admins bypass always | C. Rulesets, admins bypass by PR only | D. Rulesets, nobody bypasses (chosen) |
|---|---|---|---|---|
| Stops Friday's push | yes, if admins are included | **no**, Marcus is an admin | yes | yes |
| Several rules at once, strictest wins | one rule per branch | yes | yes | yes |
| Readers can see the rules | no | yes | yes | yes |
| Emergency fix | depends | direct push | one person, with a trail | same road, second person on call |
| Can drift unnoticed | yes | yes | somewhat | `apply-rulesets.ps1` puts it back; the audit reports it |

## Decision
**D.** The JSON in `rulesets/` is the source of truth. An emergency goes through the same road with an on-call reviewer. If the
business insists on a bypass, use **C**, never B.

## Consequences
- An org owner can still edit the ruleset. That's an audit event (streamed in T2·01), so alert on it.
- Two people must be reachable for an urgent fix.
- Signed commits are a separate ruleset, switched on after everyone signs, because one unsigned commit blocks a merge.
- The merge queue is per repo (facts R10), so it isn't in the org ruleset.
