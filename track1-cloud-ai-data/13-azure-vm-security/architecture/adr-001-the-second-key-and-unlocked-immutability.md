# ADR-001: A second key on the backups, and immutability left unlocked in the lab

**Status:** accepted · **Episode:** T1·13 · **Date:** 2026-12-30

## Context
Ransomware crews go for backups before they encrypt. The person who runs backups has the rights to weaken them, so a
stolen backup admin is the case to design for.

## Decision 1: who can weaken the backups?
| | A. Backup admin alone | B. Longer soft delete | C. Multi-user authorization (chosen) |
|---|---|---|---|
| Stops a stolen admin turning protections off | no | no | yes, refused on our run |
| Gives time to notice | 14 days | up to 180 days | the change does not happen |
| Cost in daily work | none | storage of deleted data | an approval for rare operations |

**C**, with soft delete behind it. The Resource Guard is owned by someone else, ideally in another subscription or tenant.

## Decision 2: lock immutability?
| | Locked | Unlocked (chosen for the lab) |
|---|---|---|
| An attacker with rights can switch it off | no | yes |
| The lab can be torn down the same day | no | yes |

**Production: lock it**, after a test period. The lab ships no switch that locks it.

## Decision 3: the way in
**No public IP and Bastion.** Just-in-time access on top is the design, not yet run: it needs Defender for Servers
Plan 2, which bills the whole subscription.

## Consequences
- The guard owner becomes a person the firm cannot do without. Name a deputy.
- Alerts on stopped protection are still needed. The guard does not watch for you.
