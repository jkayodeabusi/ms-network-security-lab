# ADR-001: The responder proposes, a person restarts

**Status:** accepted · **Episode:** T2·19 · **Date:** 2026-12-25

## Context
At night, something watches Velvet Row's shop. When the alert fires, it can look at the traces much faster than we can. May it also act?

## Options

| | A. Only an alert | B. It investigates and proposes (chosen) | C. It investigates and acts |
|---|---|---|---|
| First useful sentence | after somebody is awake | minutes after the alert | minutes after the alert |
| A wrong idea costs | – | one "no" | whatever it did |
| Works while we sleep | no | half of the work | yes, right or wrong |

## Decision
**B.** `mode: review`. In Azure SRE Agent that's called **Review** too. Microsoft recommends to start with it. But a new **incident response plan** starts with **Autonomous** selected, so we look at that setting each time.

One action may move to C when three things are true: it can be undone, it touches one small thing, and the proposal was right many times in a row.
**Restarting `seats` never moves.** It holds the seats in people's carts, and a restart throws them away.

## Consequences
- Somebody has to be awake for the yes. The proposal comes with numbers, so the yes or no takes a minute.
- The responder's identity can still restart all three services. The mode is a promise by the tool, the role is a wall. If you never want a restart, don't give the role.
- Held seats should live in a database. Then a restart costs nothing, and this ADR gets easier.
