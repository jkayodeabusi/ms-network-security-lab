# ADR-001: One pattern everywhere, and a block that fits the size of the leak

**Status:** accepted, not yet proven with a real paste · **Episode:** T1·18 · **Date:** 2026-12-30

## Context
Brackenfold's researchers have to share with partners. Block everything and they'll find another way, probably a worse one. Last week
somebody pasted a formulation into a public AI chatbot.

## Decision 1: how do we recognise a formulation?
| | A. Exact data match | B. Trainable classifier | C. A pattern for the code (chosen) |
|---|---|---|---|
| Triggers on a paste into a browser | no | no | yes |
| Finds a formulation without its code | only listed values | possibly | no |
| Setup | upload a table of real values | samples and training | one regular expression |

**C.** The incident was a paste, so whatever we choose has to work on a paste.

## Decision 2: what happens on a match?
| | Block everything | Only warn | By size (chosen) |
|---|---|---|---|
| One code, sent for a good reason | stopped | sent | sent, with a reason on record |
| A whole recipe book (5 codes or more) | stopped | sent | stopped, no override |
| Paste into a public AI website | stopped | sent | stopped, no override |

**By size.** With six codes, both rules match. The stricter one wins whatever the order. We still keep it at
priority 0, so a person reading the list sees the serious rule first.

## Decision 3: which AI websites?
| | Block the websites | Our own list | Microsoft's *Generative AI Websites* group (chosen) |
|---|---|---|---|
| People can still use AI with ordinary text | no | yes | yes |
| Who keeps the list up to date | us | us | Microsoft |
| Can we edit it | yes | yes | no |

**Microsoft's group.** The cost: PowerShell didn't list it on our run, so it's added to the rule in the portal once. Add a second group of
your own if a site is missing.

## Decision 4: how does it go live?
**In simulation first, then on.** The danger is forgetting the second half. `verify.ps1 -Enforced` reads the mode from Purview and fails
while a policy is still in simulation. That's the break-it.

## Consequences
- People get a safe way to say yes: put `[Partner]` in the subject and the mail goes out encrypted. **This part isn't built yet.** The service
  refused the mail template on our run.
- If the code format changes, one file changes: `scripts/sit-rulepack.xml`.
- Office 365 E5 isn't enough for the laptops. Microsoft lists Endpoint DLP under Microsoft 365 E5 and the Purview Suite.
