# ADR-001: Tests judge a fix, not the alert

**Status:** accepted · **Episode:** T2·12 · **Date:** 2026-12-24

## Context
CodeQL finds the SQL injection. Copilot Autofix, a colleague or an assistant proposes a fix. When do we call it fixed?

## Options
| | A. The alert is gone | B. The tests are green | C. Both, and a person reads the diff (chosen) |
|---|---|---|---|
| Fix 1, strip the quotes | caught: the alert stays open | caught: O'Brien finds nothing | caught |
| Fix 2, the old LDAP cleaner | **missed: the alert closes** | caught: the attack still works | caught |
| A hole in a page without tests | caught | **missed** | caught |
| Cost | none | two small tests | two small tests and five minutes |

Column A was measured with CodeQL 2.27.7 on one machine ([results](../evidence/codeql-local.txt)).

## Decision
**C.** Every fix for an injection alert brings two tests: a strange but real value, and the attack.

## Consequences
- The first two tests cost the most. After that people copy them.
- Autofix stays on. A draft that's ready is better than an alert that waits.
- Nobody merges an Autofix branch without adding the tests first, however good the text sounds.
- "The scan is green" is no longer an argument on its own.
