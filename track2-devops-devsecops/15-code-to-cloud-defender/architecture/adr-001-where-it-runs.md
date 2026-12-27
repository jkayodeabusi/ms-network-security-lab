# ADR-001: Order alerts by where the code runs first, and by severity second

**Status:** accepted · **Episode:** T2·15 · **Date:** 2026-12-24

## Context
12,000 open alerts (made up), and a team that can fix a few a week. Which one is next?

## Options

| | A. Severity only | B. Ask the teams what's important | C. Where it runs, then severity (chosen) |
|---|---|---|---|
| The exposed SQL injection | number 4,850 | depends on who answers | number 1 |
| What it needs | nothing | a meeting | a link from the running container back to its repo |
| Goes wrong when | the bug is bad, but nobody can reach it | people forget old services | a repo or an app isn't connected |
| Keeps up with changes | yes | no | yes, with every deployment |

## Decision
**C.** The link is a label that the build writes on the image. Our own `rank.mjs` makes the order visible. Defender for Cloud does the same job with many more signals, for a whole company.

## Consequences
- Every image needs a label, and every organization a connection. **What we don't know has to be visible**: "not connected" is a third answer.
- Severity still counts, inside each group.
- "Not running" isn't "never". When `quillon-recommender` ships, it goes up the list the same day.
- "Next to viewer data" comes from a tag that people write. A wrong tag gives a wrong order.
