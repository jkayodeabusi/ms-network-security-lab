# ADR-001: Each problem is caught at the earliest place that can know about it

**Status:** accepted · **Episode:** T2·16 · **Date:** 2026-12-24

## Context
There are five places to look: the editor, the push, the pull request, the deploy, and what's running. Tarnbeck ran every scanner in all of them, so
people saw the same finding three times and stopped reading.

## Decision
| Place | What it looks for | Why here |
|---|---|---|
| Editor | hints, and an AI-suggested fix | nobody else has seen the code yet |
| Push | secrets | after the push, a key has to be changed, not deleted |
| Pull request | what **this change** adds: code, packages, cloud settings | the author is still thinking about it |
| Deploy | proof of who built it (T2·09), and nothing about findings | a finding here is late news |
| Running | new advisories, drift, what the internet reaches (T2·15) | the world changes when the code doesn't |

One finding has one home. Other places link to it.

## What we give up
- The deploy gate looks "empty" to an auditor. The evidence is in the pull request.

## Rejected
- **Scan everything everywhere:** more copies, not more safety.

## What would change our mind
- Code reaches production without a pull request. Then close that road first (T2·02).
