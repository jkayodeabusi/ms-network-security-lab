# ADR-001: Prevention for everybody first, then scanning in waves, then one class at a time

**Status:** accepted · **Episode:** T2·14 · **Date:** 2026-12-24

## Context
1,400 repos, no scanning yet. How do we switch it on without losing the developers?

## Options

| | A. Everything on Monday | B. Gate first: nobody merges until the repo is clean | C. Prevention for all, scans in waves, campaigns (chosen) |
|---|---|---|---|
| Day one | 3,000 tickets | every team stops | nothing to do for anybody |
| New secrets stopped | from day one | from day one | from day one |
| Old holes | dismissed in bulk | fixed in panic | one class at a time, with a date |
| New holes | come in | stopped | stopped, once the repo's wave has the gate |
| What it costs | trust | a week of delivery | patience: weeks until the last repo is scanned |

## Decision
**C.** Push protection asks for nothing until somebody makes a mistake, so it can go everywhere at once. Scanning opens work, so it goes in waves. Old alerts go into campaigns: one class, one guide, one test.

## Consequences
- GitHub's own rollout guide says the same for the early phase: getting scanning into use comes before fixing.
- For some weeks, there are repos we haven't scanned. We know which ones, and why: they're on a list.
- The gate looks at **new** alerts only. That's a promise to the teams, so it has to stay true.
- The date comes from the team with the most alerts, not from the average.
- Take a serious class, not the biggest one. In the sample, log injection has 633 alerts and is medium. Path traversal has 342 and is high.
