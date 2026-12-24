# ADR-003: Tiers by who gets hurt

**Status:** accepted · **Episode:** T2·10 · **Date:** 2026-12-24

## Context
1,184 deploys in our example month. If each needs an approval, nobody reads them.

## Decision
| Tier | Question: if this goes wrong… | Example | Who decides | Deploys a month |
|---|---|---|---|---|
| 3 | somebody shrugs | poster site | the release gate (T2·08) | 900 |
| 2 | people lose time or money | ticket app | the gate, the required template, a flag | 260 |
| 1 | people can get hurt | station gates | a person who didn't write the change, and a wait timer | 24 |

- One identity per app. One environment or service connection per app. No "open access to all pipelines".
- Moving an app to a **lower** tier takes two approvals in the platform repo.

## What we give up
- Someone must keep the list of tiers honest.
- A bad change to a tier 3 app can go live with no person looking.

## Rejected
- **Approve everything (B):** 493 hours of waiting a month, and approvals nobody reads.
- **Tiers by team:** a team can own a poster site and a station gate.

## What would change our mind
- Tier 1 goes above 100 approvals a month → the tier is too wide. Split it.
- Fewer than ten repos → two tiers are enough.
