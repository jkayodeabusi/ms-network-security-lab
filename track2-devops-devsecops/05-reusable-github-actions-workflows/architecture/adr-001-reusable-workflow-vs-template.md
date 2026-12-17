# ADR-001: One reusable workflow, called by every repo

**Status:** accepted · **Episode:** T2·05 · **Date:** 2026-12-16

## Context
200 repos carry pasted copies of one pipeline. The copies drift, and some name runner images GitHub has retired.

## Options
| | A. Workflow template only | B. Composite action only | C. Reusable workflow + composite action + template (chosen) |
|---|---|---|---|
| A fix reaches every repo | no: a template is copied once | steps only; jobs, matrix and runner stay in each copy | yes: one change, one tag |
| Controls `runs-on` and jobs | no | no | yes |
| New repos start right | yes | no | yes (template calls the reusable workflow) |

## Decision
**C.** The reusable workflow owns jobs, matrix and runner; the composite action holds shared steps; the template makes new repos callers from day one. Callers pin `@v1`.

## Consequences
- Breaking changes need a new major tag (`v2`); `@main` callers break on the next rename (break-it).
- The platform repo becomes high-trust: branch protection and CODEOWNERS on it.
