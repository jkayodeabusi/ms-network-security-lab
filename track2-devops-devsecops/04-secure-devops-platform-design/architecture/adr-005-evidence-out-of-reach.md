# ADR-005: Evidence the owners can't touch

**Status:** accepted · **Episode:** T2·04 · **Date:** 2026-12-24

## Decision
| Source | Route | Watch out for |
|---|---|---|
| GitHub Enterprise Cloud | audit log streaming → Event Hubs → Microsoft Sentinel (T2·01) | starts the day you turn it on |
| Azure DevOps | auditing on, audit stream → Azure Monitor Logs → Sentinel | **off by default**; kept 90 days |
| GitHub Enterprise Server | log forwarding → a log server on the isolated network | reports leave by hand, not the logs |
| Emergency accounts | Entra sign-in logs → Sentinel alert | any use alerts |

The Sentinel workspace is in a subscription where platform owners have read access at most.

**First four alerts:** a ruleset changed outside the pipeline · a new enterprise owner · a stream stopped · an emergency account used.

## What we give up
Log storage costs money, and a second team has to own the workspace. T1·25 covers the cost.
