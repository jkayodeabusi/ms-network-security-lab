# ADR-004: Two answers for every bad day

**Status:** accepted · **Episode:** T2·20 · **Date:** 2026-12-25

## Context
We wrote down 13 bad days from this series. In design A, 6 have no answer. In design B, with ten tools switched on, 4 have none, and 4 of the ten tools stand alone.

## Decision
Every bad day has **at least two controls, in different places.** If one fails, the other is still there. [design/check-design.mjs](../design/check-design.mjs) removes each control in turn, and no day is left open.

We don't buy a new tool because it's good. We ask: **which bad day has only one answer?**

## What we give up
- 19 controls to look after. Most of them are a few lines in one shared place, but it's work.
- The model only knows the days we thought of.

## Rejected
- **The best tool in each class:** ten good tools, and still four holes.
- **Three answers for everything:** too much noise, and people look for the side door (T2·16).

## What would change our mind
- A real bad day that isn't on the list → it goes on the list first, and then we look for the answer.
