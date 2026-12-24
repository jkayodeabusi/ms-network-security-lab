# ADR-001: The first line is "has somebody reviewed this?"

**Status:** accepted · **Episode:** T2·10 · **Date:** 2026-12-24

## Context
Anyone in the company, a fork, or an AI agent can open a pull request. The pull request runs code before anybody has read it.

## Decision
- Pull request jobs get a clean hosted machine, a read-only token, no secrets and no cloud identity.
- An **AI coding agent is on this side of the line too**, whatever it's allowed to do elsewhere.
- Release builds **don't restore a cache**. Pull request jobs may read one.

## What we give up
- Release builds are slower: they fetch every package again.
- Tests that need a real cloud resource run after the merge, not before it.

## Rejected
- **Trust colleagues' pull requests:** a stolen laptop is a colleague too.
- **A shared cache for everything:** the cache is a way for an outsider's file to reach a trusted run.

## What would change our mind
- Release builds become so slow that people skip them → a cache that only release builds can write.
