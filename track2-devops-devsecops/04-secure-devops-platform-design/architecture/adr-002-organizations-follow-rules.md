# ADR-002: Organizations follow rules, not teams

**Status:** accepted · **Episode:** T2·04 · **Date:** 2026-12-24

## Context
Twelve teams each asked for their own organization.

## Decision
Three organizations, split by the rules the code needs:

| Organization | Holds | Extra rules |
|---|---|---|
| `products` | normal products and internal tools | the enterprise floor |
| `payments` | payment code | second reviewer, fewer members, no outside apps without review |
| `platform` | rulesets, shared workflows, automation | the fewest members; security team as code owners |

Teams are teams: synced from Entra groups, given access to repositories.

Between platforms there are two connections, both as apps on **selected** repositories: Azure Boards ↔ GitHub, and Azure Pipelines → GitHub.
Nothing is trusted automatically from the cloud to the island: approved actions are carried in with `actions-sync`, reviewed, and signed for.

## What we give up
Teams lose the freedom of their own organization. Names have to be agreed.

## What would change our mind
A new kind of rule (for example, a joint venture with outside developers) → a fourth organization. Adding one is easy; removing one isn't.
