# ADR-001: Builds read an approved list, and only one workflow may sign

**Status:** accepted · **Episode:** T2·09 · **Date:** 2026-12-24

## Context
Four questions must have an answer for every release: what's in it, who let it in, who built it, is it the same file. Developers use AI
assistants that sometimes invent package names.

## Options for the way in
| | A. npmjs directly | B. Feed with upstream, build = Collaborator (default) | C. Feed, build = Reader, `@Release` view (chosen) | D. Package firewall (preview) |
|---|---|---|---|---|
| An invented name that somebody registered | installed | **installed, and saved** | refused | refused if it's young or known bad |
| A public package that disappears | build breaks | still there | still there | build breaks |
| Work per new package | none | none | a few minutes and a person | none |
| Covers laptops and agents | no | if they use the feed | if they use the feed | yes |

## Options for the way out
| | Sign in each repo | Sign in one reusable workflow (chosen) |
|---|---|---|
| Can a product team change how it's built? | yes | no |
| What the check proves | it came from this repo | it came from this repo **and** this build |

## Decision
**C**, with one trusted build. **D** is a good extra when it leaves preview: it knows what's bad, the view knows what's yours.

## Consequences
- New packages take a request. Keep that queue short, or people will walk around it.
- The trusted build is now the most valuable repo Orrin has: CODEOWNERS, rulesets (T2·02), immutable releases.
- Every deploy must verify. A signature that nobody checks does nothing.
- `.npmrc` decides whether any of this is used. It needs an owner, and the network should back it up.
