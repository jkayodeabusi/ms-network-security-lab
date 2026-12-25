# ADR-005: The line is a circle

**Status:** accepted · **Episode:** T2·20 · **Date:** 2026-12-25

## Context
Most drawings of a pipeline end at "production". But that's where the real news comes from: a slow page, a new hole in an old package.

## Decision
What we see in production goes back to **plan**, as an issue with numbers and the commit. It takes the same road as everything else: branch, review, build, release. Also at night, also for a small fix.

Four numbers show if the circle turns: how often we release, how long a change takes, how many releases go wrong, and how long until it's good again. We read them once a month, for teams, never for persons.

## What we give up
- A quick change by hand in the portal. It's gone after the next deployment anyway.

## Rejected
- **Fix it in production, write it down later:** "later" is a nice word.
- **Alerts to a shared mailbox:** everybody gets them, so nobody has them.

## What would change our mind
- The circle is too slow for an emergency → make it shorter, not open (T2·16).
