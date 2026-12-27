# T2·05 · Building Reusable GitHub Actions Workflows for 200 Repositories

**The video:** Track 2 · Block B · GH-200 (Author and manage workflows; Consume and troubleshoot workflows; Author and
maintain actions; Manage GitHub Actions for the enterprise) · AZ-401 (pipeline templates).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/05-reusable-github-actions-workflows/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-reusable-workflow-vs-template.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - **GitHub Free organization** is enough. The lab repos are **public**, so GitHub-hosted minutes are free.
>   If you set `Visibility = 'private'` in config, runs use your plan's included minutes (Free: 2,000 a month), and
>   the reusable workflow repo needs its Actions access setting opened to the org (the deploy script does that).
> - **Copilot** (the AI beat) needs any Copilot plan, including Copilot Free. It's optional: the review checklist
>   works on any draft.
> - **Azure DevOps** (step 11, optional) needs an Azure DevOps organization with one free hosted job. We ran it live on 2026-12-27.
> - Nothing in this lab touches Azure.

> ⚠️ **Use a test organization, never your main one.** The scripts create repos, push code, tag releases and start
> workflow runs. They refuse to run unless the org name in config contains `test` (change `TestOrgMustContain` only
> if you understand why it's there). Every repo they create carries the topic `ms-security-lab-t205`, and teardown
> deletes only repos with that topic.

## The story

Brightwell Retail (fictional, a composite incident) runs 200 microservices. A green build ships; production crashes six
minutes later. The run log's **Set up job** step shows the build ran on **Ubuntu 26.04**, because `ubuntu-latest`
moved, while production runs 24.04. The REST API then finds the real cause: dozens of pasted copies of the same
pipeline, drifting apart, some on runner images GitHub has already retired.

The fix: **one reusable workflow, called by every repo**, pinned to a release tag.

## What each piece does here

| Piece | Job here | Stops | The one setting |
|---|---|---|---|
| Run log "Set up job" | names the runner image that built the release | a release built on an OS nobody chose | read it first |
| REST contents API (`drift-report.ps1`) | reads every workflow file in the org | guessing how many copies exist | flags retired, deprecated and floating labels |
| Reusable workflow `build-service.yml` | the one pipeline: inputs, secrets, outputs | 200 drifting copies | `on: workflow_call` + `permissions: contents: read` |
| Matrix + `needs` + YAML anchors | one test job per Node version; build waits | version drift hidden in copies | `fail-fast: false`; anchors `&`/`*` |
| Cache, artifact, outputs, job summary | speed, the result, its name, the evidence | rebuilding everything; lost builds; blind incidents | `GITHUB_OUTPUT` → job output → workflow output |
| Composite action `setup-and-test` | the shared steps | the same steps pasted twice | `runs: using: composite` |
| Callers (orders-api, payments-api) | 15 lines each | pasting the pipeline | `uses: …/build-service.yml@v1` |
| Org workflow template (`.github`) | repo 201 starts as a caller | new repos copying an old pipeline | `workflow-templates/*.yml` + `.properties.json` |
| Copilot Chat draft → review | proposes a workflow | typing YAML from memory | a human review against `ai-review/README.md` |
| Azure Pipelines extends template | the same design in Azure DevOps | pipelines skipping approved steps | `resources.repositories` ref `refs/tags/v1` |

## Prerequisites

1. A **test GitHub organization** you own (create a free one: your profile → **Your organizations** → **New
   organization** → **Free**). Name it with `test` in it, e.g. `yourname-actions-test`.
2. **GitHub CLI** (`gh`) 2.60 or later, signed in with the scopes the scripts need:

   ```powershell
   gh auth login --scopes "repo,workflow"
   ```
   ```powershell
   gh auth setup-git
   ```

   Teardown also needs `delete_repo`: `gh auth refresh --scopes delete_repo`. Each script checks its scopes first and
   names any that are missing.
3. **git**, and **PowerShell 5.1 or 7**.
4. Optional: **Node.js 22+** to run the service tests locally (`npm test` in any `service-repos/*`).

## Your values stay on your machine

The scripts read `scripts/config.psd1`, then `scripts/config.local.psd1` (git-ignored) if it exists:

```powershell
@{ Org = '<your-test-org>' }
```

Run-time output (run IDs, the drift CSV, the merge-key result) goes to `state/`, which is git-ignored too.

## Run it

```powershell
./scripts/deploy.ps1 -WhatIf      # shows every repo, push and tag it would create; changes nothing
./scripts/deploy.ps1              # creates the repos; each caller's push starts its first CI run
./scripts/verify.ps1              # waits for the runs, then prints PASS / FAIL / INFO per step
./scripts/drift-report.ps1        # read-only: every workflow file in the org, as a table + CSV
```

Then the break-it ([break-it.md](break-it.md)), and teardown:

```powershell
./scripts/teardown.ps1 -WhatIf
./scripts/teardown.ps1
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Drift report over the REST API | `scripts/drift-report.ps1` | — |
| 2 | Reusable workflow, tagged `v1` | `platform-workflows/.github/workflows/build-service.yml` | [G2](guide/click-through.md#g2) |
| 3 | YAML anchors (and the merge-key test) | `build-service.yml` `&build-env`; `anchors-merge-key-test.yml` | — |
| 4 | Matrix + `needs` | `build-service.yml` `strategy.matrix` | — |
| 5 | Cache, artifact, outputs | `build-service.yml` build job | [G5](guide/click-through.md#g5) |
| 6 | Composite action | `platform-workflows/.github/actions/setup-and-test/action.yml` | — |
| 7 | Runner image pinned and printed | `runner-label` input; summary step | [G7](guide/click-through.md#g7) |
| 8 | Callers pinned `@v1` | `service-repos/*/.github/workflows/ci.yml` | — |
| 9 | Org workflow template | `org-dotgithub/workflow-templates/` | [G9](guide/click-through.md#g9) |
| 10 | Re-run failed jobs | `gh run rerun <id> --failed` | [G10](guide/click-through.md#g10) |
| 11 | Azure Pipelines version, and three ways around it | `azure-pipelines/`, `scripts/prove-azure-pipelines.ps1` | [G11](guide/click-through.md#g11) |
| AI | Copilot draft → review | `ai-review/` | [G-AI](guide/click-through.md#g-ai) |

## Folder map

```
platform-workflows/      becomes <org>/platform-workflows (reusable workflow, composite action, merge-key test)
service-repos/           orders-api and payments-api (callers), legacy-cart (a pasted copy, manual-only)
org-dotgithub/           becomes <org>/.github (the workflow template)
azure-pipelines/         the same design as an Azure Pipelines extends template, plus three bypass tries
ai-review/               the review checklist; your Copilot draft goes here on recording day
scripts/                 config, deploy, verify, drift-report, break-it, teardown; prove-azure-pipelines for step 11
guide/                   click-through for the pages that have no API
architecture/            diagram, solution report, ADR, threat notes, interactive report
evidence/                real output, dated
```

`__ORG__` in the YAML is replaced with your org name when the deploy script pushes each repo. The files here stay
generic.

## Tested

Run end to end in a GitHub Free test org on 2026-12-16: `deploy.ps1` → `verify.ps1` (all PASS) → `drift-report.ps1`
→ `break-it.ps1` (orders-api on `@main`: startup failure; payments-api on `@v1`: green) → `break-it.ps1 -Restore` →
`verify.ps1` (all PASS again). Output in [`evidence/`](evidence/), screenshots in [`guide/`](guide/click-through.md).
The live run found three bugs, all fixed: Windows PowerShell 5.1 stopped on gh's normal error output, non-ASCII text
reached GitHub as "?", and two verify patterns matched the echoed script line instead of its output.

## Known limits (said honestly)

- **Merge keys (`<<:`) are not supported.** Tested 2026-12-16: GitHub refused the file (`HTTP 422 … A mapping was not
  expected`), and actionlint agrees. Use anchors `&` and aliases `*` only. The test file stays as evidence.
- **"Set up job" names the image:** confirmed 2026-12-16 (`Image: ubuntu-24.04`).
- **Lockfiles don't pin reusable workflows** (see T2·06): the ref in `uses:` is the only pin. Use a tag, or a full
  SHA for the most sensitive pipelines.
