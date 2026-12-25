# ADR-004: An exception is a promise with a date

**Status:** accepted · **Episode:** T2·16 · **Date:** 2026-12-24

## Context
There will always be a good reason to say "not now". Without a rule, it becomes "never", and nobody remembers who said it.

## Decision
An exception needs five things: an **owner**, a **reason**, an **end date** (90 days at most), a **second person** who says yes, and a place where
everybody can see it. An AI agent may ask for one. It may never approve one.

- Secrets: delegated bypass. Requests wait for a reviewer and expire after 7 days.
- Code and packages: dismissal requests (T2·14).
- Everything else: a file like [design/exceptions.example.json](../design/exceptions.example.json), checked by a script.

## What we give up
- Speed on the day somebody asks.

## Rejected
- **A comment in the code that switches the rule off:** no date, no second person, and nobody sees it.

## What would change our mind
- The same exception is asked for five times → the rule is wrong, not the people.
