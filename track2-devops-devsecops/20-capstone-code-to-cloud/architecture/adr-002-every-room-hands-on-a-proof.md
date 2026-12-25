# ADR-002: Every room hands on a proof

**Status:** accepted · **Episode:** T2·20 · **Date:** 2026-12-25

## Context
"Is this the version we reviewed?" In the old line, the answer was "it should be".

## Decision
A stage doesn't believe the stage before it. It **checks a proof**:

| From | Hands on | The next stage checks |
|---|---|---|
| plan | an issue and a work item | the pull request names it |
| code | a reviewed commit | the ruleset: tests, scan, a second person |
| build | an image with a signed origin | who built it, from which commit (T2·09) |
| release | a deployment record | – it's how we find our way back |
| run | traces and findings, with the commit | an owner gets them (T2·15) |
| respond | an incident with numbers | plan: it starts again |

## What we give up
- An image from somewhere else can't be deployed, also when it's 2 a.m. and it would help.

## Rejected
- **Trust the tag `latest`:** a tag is a sticky note. Anybody can move it.
- **A spreadsheet of releases:** it's right on the first day.

## What would change our mind
- A proof that nobody ever checks → check it, or stop making it.
