# ADR-003: Old findings never block new work

**Status:** accepted · **Episode:** T2·16 · **Date:** 2026-12-24

## Context
Tarnbeck has years of findings. The person who touches a file isn't the person who made its problems, and often can't fix them today.

## Decision
- Old findings go to the team that owns the repo, in campaigns with a date (T2·14).
- Days to fix: critical 7, high 30, medium 90. If the internet can reach it in production: 2, 7, 30 (T2·15 tells us which).
- A team that misses its dates talks to its manager, not to a red cross on somebody's pull request.

## What we give up
- An old serious problem can live for a few days next to brand new code.

## Rejected
- **"You touched it, you fix it":** people stop touching old files. That's how old files become dangerous.

## What would change our mind
- The number of old serious findings doesn't go down for two months.
