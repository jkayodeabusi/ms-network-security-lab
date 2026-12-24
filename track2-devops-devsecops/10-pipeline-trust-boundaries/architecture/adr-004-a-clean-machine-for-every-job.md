# ADR-004: A clean machine for every job

**Status:** accepted · **Episode:** T2·10 · **Date:** 2026-12-24

## Context
The shared pool stays on between jobs. The station gates are on a private network with no way in from the internet.

## Decision
| Job | GitHub Actions | Azure Pipelines |
|---|---|---|
| Pull requests, small checks | hosted, 1-core | Microsoft-hosted |
| Builds, tier 2 and 3 deploys | hosted, 2-core | Microsoft-hosted |
| Tier 1 deploys | hosted runners **in our Azure virtual network**, runner group for one repo | **Managed DevOps Pool** in our virtual network, one pipeline allowed |
| Special hardware, no cloud at all | self-hosted, one job per machine, then rebuilt | the same |

## What we give up
- Private networking needs GitHub Team or Enterprise Cloud, and is billed per minute.
- No warm machines: every job starts from zero.

## Cost
GitHub rounds **each job** up to a minute. A 20-second check costs 60. So small checks go to the smallest machine, and related ones are
joined into one job. In the example month: C $633, against $1,665 for everything on private machines.

## Rejected
- **One self-hosted machine "just for the gates":** it stays on, it has the network, and it's the first thing an attacker looks for.
- **A static IP allow-list:** it lets in every job on that runner, not only ours. Fine as an extra, not as the lock.

## What would change our mind
- The gates lose their cloud connection → their own machines, rebuilt after each job.
