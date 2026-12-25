# ADR-001: The AI gets wishes, not rights

**Status:** accepted · **Episode:** T2·18 · **Date:** 2026-12-25

## Context
An AI should sort bug reports from strangers, every night, with nobody watching. What may it do by itself?

## Options

| | A. A script with an AI key and `issues: write` | B. The AI suggests, a person clicks | C. The AI wishes, a second job checks (chosen) |
|---|---|---|---|
| 400 reports a week | done | 400 clicks | done |
| An order in a report | gets obeyed | a tired person | refused, and a person is called |
| What can go wrong at most | everything the token can do | little | a wrong label, one odd comment |
| Work to set up | small | none | one Markdown file |

## Decision
**C**, with GitHub Agentic Workflows: `issues: read` for the AI, and `safe-outputs` for the rest. **Closing isn't on the list.** On top, our own rule without any AI: a refused wish gets the label `needs-human`.

## Consequences
- The list has to stay boring. If a wrong action would hurt, it doesn't go on the list.
- A label can still be wrong. Somebody reads a sample every week.
- Two walls look at the same wish. Lose the first one and the second doesn't matter: see [break-it](../break-it.md).
- MCP servers follow the same idea: read-only first. A write tool needs its own decision.
- If the AI should open pull requests some day, that's a new decision, and T2·17's walls come first.
