# ADR-005: The emergency lane is shorter, not open

**Status:** accepted · **Episode:** T2·16 · **Date:** 2026-12-24

## Context
An urgent fix once waited nine hours for a medium finding in a test file. After that, somebody made an "emergency" switch that turned everything off.

## Decision
- The emergency lane skips the **slow** checks: deep code scanning and cloud settings. They run afterwards, within 24 hours, and somebody reads them.
- It never skips the **fast** ones: secrets, bad packages, a second person, and proof of the build. These take minutes.
- Every use is written down and discussed the next working day.
- A broken scanner is an emergency too: it uses this lane. Nobody switches the rule off.

## What we give up
- For up to 24 hours, a fix may carry a problem we haven't seen.

## Rejected
- **A full bypass for administrators:** the most dangerous day is the worst day to have no checks.

## What would change our mind
- The lane is used more than twice a month. Then the normal lane is too slow.
