# ADR-002: Build and deploy are strangers

**Status:** accepted · **Episode:** T2·10 · **Date:** 2026-12-24

## Context
A build runs hundreds of other people's packages. A deploy holds the powerful identity. Today one job does both.

## Decision
- The **build** makes a file. It has no deploy identity.
- **Signing** is its own job in the trusted build (T2·09).
- The **deploy** runs nothing from the internet. It takes a file, checks who built it, and puts it in place.
- Only a file with proof crosses the line.

## What we give up
- One more job per release, and the minutes it's rounded up to.
- Debugging is less direct: you can't rebuild inside the deploy job.

## Rejected
- **One job with "careful" steps:** every step in a job can read what the others left behind.

## What would change our mind
- Nothing we can think of. This is the line to draw first.
