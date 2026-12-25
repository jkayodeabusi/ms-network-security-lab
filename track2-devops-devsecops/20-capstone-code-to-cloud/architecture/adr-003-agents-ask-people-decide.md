# ADR-003: Agents ask, people decide

**Status:** accepted · **Episode:** T2·20 · **Date:** 2026-12-25

## Context
Three agents: one writes code, one sorts reports, one looks at incidents. All three read text that strangers can write. We assume that one day, one of them will believe something it shouldn't.

## Decision
An agent may **read**, **propose**, and do small things that can be undone: a label, a comment, its own branch.
An agent may never **merge, approve, sign, deploy, restart or delete.** For those, it asks.

| A person says yes | Why there |
|---|---|
| the pull request (a code owner, and not the person who sent the agent) | last cheap moment |
| a release that can't be undone | big blast radius |
| every change during an incident | people are tired, and agents are sure of themselves |

The limits are in **roles and rules**, not in the prompt.

## What we give up
- Speed at night. A good proposal may wait until somebody wakes up.

## Rejected
- **A better prompt:** a prompt is a wish.
- **Agents that check agents:** useful as a second reader, never as the yes.
- **A person for everything:** after 200 yes-clicks, nobody reads any more.

## What would change our mind
- One kind of action was right 50 times in a row, can be undone, and touches one small thing → it may run by itself. **One action, not the agent.** (50 is our own number.)
