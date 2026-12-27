# T2·05 · Building Reusable GitHub Actions Workflows for 200 Repositories

**Solution report** · status: **built, checked offline and run in a test org 2026-12-16** (verify all PASS, break-it reproduced and restored); Azure Pipelines version run live 2026-12-27 · real output in [`../evidence/`](../evidence/), screenshots in [`../guide/`](../guide/click-through.md)

| | |
|---|---|
| **Company** | Brightwell Retail, 200 microservices (fictional; a composite incident) |
| **The problem** | a green build ships and production crashes six minutes later, because `ubuntu-latest` moved to 26.04 and dozens of pasted pipeline copies have drifted apart |
| **What must stay true** | every repo builds the same way, on an image someone chose; a pipeline change is one reviewed change, not 200 |
| **Track and tags** | Track 2 · Block B · GH-200 / AZ-401 |

## 1. Investigation, clue by clue
1. **Which image built it?** The run log's **Set up job** step: Ubuntu 26.04. Production runs 24.04.
2. **How many repos share the problem?** `drift-report.ps1` reads every workflow file through the REST contents API and flags retired, deprecated and floating labels.
3. **What replaces the copies?** One **reusable workflow** (`on: workflow_call`) with typed inputs, secrets and outputs, pinned to `ubuntu-24.04`.
4. **How do teams use it?** A 15-line **caller** pinned `@v1`; new repos start from the **org workflow template**.
5. **How do we see what happened next time?** Cache, artifact, outputs and a **job summary** that prints the image.

## 2. Every piece and its job
See the table in the [README](../README.md#what-each-piece-does-here).

## 3. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Find the drift | drift report; Set up job | a count of copies and retired labels |
| 2 · One pipeline | `build-service.yml`, matrix, anchors, pinned runner | the contract, tagged v1 |
| 3 · Fast and traceable | cache, artifact, outputs, summary; composite action | every run says what built it |
| 4 · Callers | orders-api, payments-api `@v1` | zero pasted pipelines |
| 5 · AI draft, human review | Copilot draft vs `ai-review/README.md` | a review checklist |
| 6 · New repos | `.github` workflow template | repo 201 starts right |
| 7 · Azure Pipelines | extends template, `refs/tags/v1`, variable group | the same design for AZ-401; two bypasses refused, one allowed by our own parameter |

## 4. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | demo service tests | PASS 2/2 in each of the 3 services (2026-12-16) |
| B | every YAML/JSON and PowerShell file parses | PASS: 14 YAML/JSON, 7 PowerShell (2026-12-16; `evidence/offline-checks.txt`) |
| C | bug found offline | `break-it.ps1` broke in PowerShell 5.1 (UTF-8 without BOM); all Track 2 scripts now saved with BOM |
| D | runner-images README | `ubuntu-latest` = 26.04; macOS 14 retired 2026-11-02 |
| E | Ubuntu 22.04 deprecation | from 2026-09-17, retired 2027-04-17 |
| F | merge key (`<<`) on GitHub | **refused**: `HTTP 422 … (Line: 18, Col: 11): A mapping was not expected`. Not supported (`evidence/merge-key-2026-12-16.txt`) |
| G | matrix | PASS: payments-api ran test (22), (24), (26), then build |
| H | runner image | PASS: Set up job `Image: ubuntu-24.04`, `Version: 20261129.29.1`; summary `ImageOS ubuntu24` |
| I | callers on `@v1` | PASS: both green; artifact, cache and output reached the caller (`evidence/verify-2026-12-16.txt`) |
| J | break-it | orders-api on `@main`: startup failure, *Invalid input, node-versions is not defined in the referenced workflow*. payments-api on `@v1`: success. Restored; verify PASS |
| K | org template | PASS: *Brightwell service CI* is the first card on the New workflow page |
| L | actionlint 1.7.12 | only the merge-key test file is flagged (`evidence/actionlint.txt`) |
| M | bugs found by the live run | PS 5.1 stopped on gh's normal stderr; non-ASCII text reached GitHub as "?"; two verify patterns matched the echoed script line. All fixed in `_common/GitHubLab.ps1` and `verify.ps1` |

## 5. Decisions and limits
- [ADR-001](adr-001-reusable-workflow-vs-template.md): reusable workflow, not a template or a composite action, for the pipeline.
- Workflow-level `env` in the caller doesn't reach the called workflow (facts A11); the called workflow can only lower token permissions (A10).
- Lockfiles (T2·06) don't pin reusable workflows; the `uses:` ref is the only pin (A25).
