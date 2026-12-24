# ADR-001: The person who is blocked doesn't decide alone

**Status:** accepted, waiting for the paid plan · **Episode:** T2·11 · **Date:** 2026-12-24

## Context
Push protection is on. By default, everyone who can write to the repo can also wave a key through by giving a reason. Two of the three reasons
create an alert that's already closed.

## Options
| | A. Default: anyone, with a reason | B. A reviewers' team (chosen) | C. Nobody |
|---|---|---|---|
| Who decides | the person who's in a hurry | someone who isn't | owners and security managers, always |
| Leaves an open question | only for "I'll fix it later" | yes: a request, with a name | — |
| A false alarm at 5 p.m. on Friday | solved in a minute | waits for a person | waits for an owner |
| Cost | free on public repos | Secret Protection, per committer | Secret Protection |

## Decision
**B**, with at least two people in the team. Until the plan is paid for: **A plus a weekly look at everything that was waved through**
(`scripts/triage-alerts.ps1`).

## Consequences
- The team must answer quickly. A slow approval teaches people to hide keys better: Base64, a screenshot, a chat message.
- **Nobody is exempt.** An exempt actor skips the check completely. A migration robot can have it for a day, with an end date in the ticket.
- Agents ask too. An assistant never picks the reason itself.
- Rotation doesn't wait for the review. If the key ever left the laptop, change it.
