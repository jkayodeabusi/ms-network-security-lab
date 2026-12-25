# T2·02 · Protecting GitHub Branches with Rulesets, CODEOWNERS and Merge Queue

**Solution report** · status: **run live in a test org 2026-12-24, all checks PASS** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Tillbridge (fictional), payments for small shops |
| **The problem** | a forced push from an old clone removed a merged security fix, and the release shipped the bug again |
| **What must stay true** | main only moves forward; the right person looks; the tests pass on what will really be merged; exceptions are visible |
| **Track and tags** | Track 2 · Block A · AZ-401, GH-100 |

## 1. The road
1. **Laptop:** a pre-push hook warns. It can be skipped, so nothing depends on it.
2. **Ruleset:** no force-push, no deletion, pull requests only, squash only, nobody on the bypass list. Release tags can't move.
3. **Code owners:** the payments team reviews payments code, and the files that guard it.
4. **Check:** `test`, reported by GitHub Actions and nobody else.
5. **Queue:** tests each change on top of the latest main and the changes ahead of it.

[AI workload] The Copilot agent travels the same road, on its own branch, and can't approve or merge.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Feel the problem | repo with two commits; `break-it.ps1 -Phase Before` | the fix disappears |
| 2 · Rules | branch and tag rulesets | main only moves forward |
| 3 · Eyes and proof | CODEOWNERS; required check | the right reviewer, and tests that count |
| 4 · Queue | merge queue; `merge_group` trigger | the future main is tested |
| 5 · Scale | org ruleset, push rules, Azure Repos policies (optional) | one floor for forty repos |
| 6 · Break it | phases After and Bypass; `bypass-audit.ps1` | refused, then the quiet hole, then the record |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | every PowerShell and JSON file parsed; actionlint | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | forced push from an old clone, plain Git | accepted; fix gone; tests fail (`evidence/local-proofs.txt`) |
| C | same push, server refuses rewrites | refused; fix still there |
| D | pre-push hook, then `--no-verify` | refused, then accepted |
| E | two green PRs, no Git conflict, merged together | tests fail |
| F | secret deleted in a new commit | still in history |
| G | five tries against the rulesets | all refused (live 2026-12-24; `evidence/verify.txt`) |
| H | force-push phases Before, After, Bypass on GitHub | fix lost, refused, fix lost again (`evidence/live-run.txt`) |
| I | bypass on record in the rule-suites API | found by `bypass-audit.ps1` (`evidence/live-run.txt`) |
| J | Azure Repos: force-push before and after the policies, direct push, self-approved pull request | fix lost, then all refused (live 2026-12-24; `evidence/azure-repos.txt`) |

## 4. Decisions and limits
- [ADR-001](adr-001-rulesets-empty-bypass.md): rulesets as JSON, nobody on the bypass list.
- Exhibits B and C use a local Git server; G to I ran in a test org.
- A full merge through the queue needs a second account to approve.
- Push rules and the org ruleset are written and parsed, and off by default. Azure Repos ran live in a separate test project.
