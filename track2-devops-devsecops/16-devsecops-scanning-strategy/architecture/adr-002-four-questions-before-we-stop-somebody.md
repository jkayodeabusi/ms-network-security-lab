# ADR-002: Four questions before we stop somebody

**Status:** accepted · **Episode:** T2·16 · **Date:** 2026-12-24

## Context
In our example month, a gate on everything stops people 3,450 times. It was worth it 6 times in 100. People learn from that, and what they learn is to look for the way around.

## Decision
A finding stops a pull request only when all four answers are yes:
1. **Is it new?** This change brings it.
2. **Is it serious?** High or critical.
3. **Are we sure?** This rule has a good record with us. A new scanner starts by reporting.
4. **Can this person fix it now?** It's in the code they're changing.

Secrets are simpler: a real-format key is always stopped, at the push.
Everything else is **reported**, with an owner and a date. A report without a date is a wish.

The rules are in [design/strategy.json](../design/strategy.json), and [design/decide.mjs](../design/decide.mjs) applies them.

## What we give up
- Medium findings reach the main branch. They have 90 days.

## Rejected
- **Stop everything:** it stops the wrong things most of the time.
- **Report everything:** 224 serious problems go through in the same month.

## What would change our mind
- Fewer than half of our stops are worth it → a rule goes back to reporting.
- A serious bug came from a "medium" → that rule moves up, not every medium.
