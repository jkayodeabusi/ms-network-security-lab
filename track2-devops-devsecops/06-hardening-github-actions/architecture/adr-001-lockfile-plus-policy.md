# ADR-001: Lockfile plus an org policy, instead of hand-pinned SHAs

**Status:** accepted · **Episode:** T2·06 · **Date:** 2026-12-16

## Context
Quillstack's workflows named third-party actions by tag. A moved tag ran new code. The fix must survive hundreds of
workflows, Dependabot updates, and teams that forget.

## Options
| | A. Full SHAs by hand | B. Lockfile only | C. Lockfile + SHA pinning + Require lockfile policy (chosen) |
|---|---|---|---|
| Moved tag changes what runs | no | no | no |
| Transitive actions pinned | no: only the action you name | yes | yes |
| Readable workflows | no: 40-char SHAs everywhere | yes: tags stay, the lock holds SHAs | yes |
| A team can skip it | yes | yes | no: unlocked, unpinned workflows are blocked |
| Updates | manual SHA edits | Dependabot updates the lock in the same PR | same as B |

## Decision
**C.** The lockfile pins everything, including what actions use inside; the policy makes it the rule; a lockfile counts
as SHA pinning for onboarded workflows (facts P7), so teams don't get two systems.

## Consequences
- Roll out with an audit first, one repo, then org-wide (Enterprise can use `evaluate` mode first).
- `gh actions-lock --verify` on every PR, and the lock under CODEOWNERS.
- Reusable workflows still need a SHA in `uses:`; the lock doesn't cover them.
- A lock doesn't make an action safe: review before you lock.
