# ADR-001: Six small rooms, six keys

**Status:** accepted · **Episode:** T2·20 · **Date:** 2026-12-25

## Context
Penhallow's old pipeline used one service account for everything: read the code, build it, deploy it, restart it. It was easy. Whoever had that account had the company.

## Decision
The line has six stages: plan, code, build, release, run, respond. **Each one has its own identity**, and none of them has a password that lives for months.
- People sign in with SSO (T2·01). Workflows get a short token (T2·03, T2·07).
- The identity that **builds** can't deploy. The identity that **deploys** can't build, and works only from the production environment.
- The app that runs can read its own data. It can't touch the pipeline.

[design/reference.json](../design/reference.json) holds the list, and [design/rules.mjs](../design/rules.mjs) checks it.

## What we give up
- More identities to look after. We create them with code, or nobody will know them in a year.

## Rejected
- **One strong account with a very good password:** one theft, everything gone.
- **One identity for each repo:** better, but the build could still deploy.

## What would change our mind
- A stage has no work left of its own → join two rooms, on purpose, and write it down.
