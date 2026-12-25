# ADR-001: Walls outside the agent, not only words inside it

**Status:** accepted · **Episode:** T2·17 · **Date:** 2026-12-25

## Context
An agent reads text that strangers wrote, and it can run commands. How do we stop it from obeying a stranger?

## Options

| | A. Better instructions | B. No agent | C. Assume it obeys, and build walls (chosen) |
|---|---|---|---|
| Plain attack | often refused | – | refused by the hook |
| Disguised attack | depends on the day | – | blocked by the firewall |
| Can we test it? | not really: the answer can change | – | yes, with a script that always obeys |
| Cost | none | all the help is gone | a short list to look after |

## Decision
**C.** Instructions stay, because they prevent honest mistakes. But every rule that has to hold sits **outside** the agent: a hook, a firewall, a ruleset, an empty secret store.

## Consequences
- Four walls, and each one alone has a hole. The live run shows it: the hook was fooled twice.
- The agent can't change its own walls: `.github` needs the approval of a code owner.
- A new package registry means one new line in the list, and somebody who says yes.
- Hooks stay small. GitHub's hook contract says that a hook which times out lets the call through.
- If the agent ever needs a secret, this decision has to be made again.
