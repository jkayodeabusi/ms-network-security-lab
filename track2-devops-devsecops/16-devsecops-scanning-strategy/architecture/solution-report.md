# T2·16 · Designing a DevSecOps Scanning Strategy: Prevention-First or Gate-Based

**Solution report** · status: **a design, checked 2026-12-24** · nothing deployed

| | |
|---|---|
| **Company** | Tarnbeck Water (fictional) |
| **The problem** | a gate stopped an urgent fix for nine hours, and in the same week a storage key went out in a repo that "only reported" |
| **What must stay true** | serious new problems don't get in; people are stopped rarely and for a good reason; every "not now" has an end |
| **Track and tags** | Track 2 · Block C · GH-500, AZ-401 (shared with SC-100) |

## 1. Five decisions
| | Decision | Record |
|---|---|---|
| 1 | The earliest place that can know | [ADR-001](adr-001-the-earliest-place-that-can-know.md) |
| 2 | Four questions before we stop somebody | [ADR-002](adr-002-four-questions-before-we-stop-somebody.md) |
| 3 | Old findings never block new work | [ADR-003](adr-003-old-findings-never-block-new-work.md) |
| 4 | An exception is a promise with a date | [ADR-004](adr-004-an-exception-is-a-promise-with-a-date.md) |
| 5 | The emergency lane is shorter, not open | [ADR-005](adr-005-the-emergency-lane-is-shorter-not-open.md) |

## 2. Order of work
| Phase | What | Done when |
|---|---|---|
| 1 · See | scanners on, in every repo, reporting only | coverage is above 95% |
| 2 · Prevent | push protection, editor hints, golden templates | fewer new findings, with no gate |
| 3 · Small gate | the four questions, first in evaluate mode, then for real | more than half of the stops are worth it |
| 4 · Dates | owners, due dates, exceptions that end | no exception without an end date |
| 5 · Numbers | five numbers, one meeting a month | a rule changed because of a number |

Turn on the scanner **before** the rule. GitHub's code scanning rule also stops a pull request when the tool isn't set up in that repo.

## 3. Five numbers
| Number | Why | Worry when |
|---|---|---|
| Coverage | a green board can mean nobody looked | below 95% |
| Stops that were worth it | the health of the gate | below 50 in 100 |
| Days to fix, serious ones | what the dates mean in real life | longer than the due date |
| Open exceptions, and the oldest | "not now" becomes "never" | any past its end date |
| Uses of the emergency lane | the normal lane is too slow | more than 2 a month |

The limits are our choices, not a standard.

## 4. The same process in Microsoft's words
| Step | Microsoft cloud security benchmark v2 | Episode |
|---|---|---|
| Threat model first | DS-1 | T2·04, T2·10 |
| Packages | DS-2 | T2·09, T2·13 |
| Protect the platform | DS-3 | T2·01 to T2·07 |
| Code scanning | DS-4 | T2·11, T2·12 |
| Test the running app | DS-5 | not built in this series; run it after the deploy to a test environment |
| Safe deploys | DS-6 | T2·08, T2·15 |
| Log and watch | DS-7 | T2·19 |

DS-4 asks for quality gates that block critical and high findings. Our gate does that for **new** ones, and puts a date on old ones.
That's a choice. Write it down, so an auditor doesn't have to guess.

## 5. How it was checked
| Check | Result |
|---|---|
| Three strategies on one made-up month | a model, not a test (`evidence/design-model.txt`) |
| Nine findings through the rules; three exceptions | as expected, same file |
| Three bad days | answered in `threat-notes.md`, with what's still open |
| Vendor facts | opened on 2026-12-24 |
| Live test | none: design only. T2·11 to T2·15 build the parts |
