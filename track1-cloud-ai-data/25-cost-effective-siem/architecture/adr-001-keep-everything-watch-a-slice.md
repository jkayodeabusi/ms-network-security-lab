# ADR-001: Keep every firewall line in the lake, and watch a slice

**Status:** accepted · **Episode:** T1·25 · **Date:** 2026-12-30

## Context
Firewall logs are the largest source. Keeping them all in analytics for two years is the biggest item on the bill, and
dropping them left an investigation with no evidence.

## Decision 1: where do the firewall logs go?
| | A. Drop them | B. All in analytics | C. Lake, with a severity 7+ copy in analytics (chosen) |
|---|---|---|---|
| Evidence after a breach | none | all | all |
| Rules can watch | nothing | every line | the copied slice only |
| Monthly figure for 50 GB a day | $0 | about $10,980 | about $365 plus the slice |

**C.** The price is that a threat which only shows up in low-severity lines raises no alert. Find it by querying the
lake, or widen the slice.

## Decision 2: what is the daily cap for?
It is a safety net against a source that runs away, with an alert. It is not a cost control: once it is reached the
data is lost. Cost is controlled by the tier and by the transformation.

## Decision 3: what does the slice depend on?
On the firewall's severity field. Check how your firewall assigns severity before trusting a threshold of 7.
