# T2·05 · Click-through (pages the API doesn't cover, and where to look)

Most of this lab is code: the YAML is the configuration, and `deploy.ps1` publishes it. These are the pages you
**look at** or **set by hand**, each tagged with the step number the scripts and video chips use.

Labels checked against GitHub's docs on 2026-12-16. GitHub moves buttons now and then; if a label differs, the
**Where it lives** line tells you which settings area to search.

> **Screenshots: captured 2026-12-16** from a real run in a test org (`deploy.ps1`, `verify.ps1`, `break-it.ps1`), then
> redacted: org name, username, avatar and the account menu are pixelated. 12 of 16 are in; the table says why the
> other four aren't.

### Screenshot list

| Step | File | Shows | Status |
|---|---|---|---|
| 01 | `img/t2-05-step-01-drift-report.png` | drift-report.ps1 output: legacy-cart flagged RETIRED / DEPRECATED / FLOATING, write-all | done |
| 02 | (none) | Settings > Actions > General > **Access** | not shown: that section appears only on private or internal repos, and the lab's platform-workflows is public |
| 02 | `img/t2-05-step-02-release-v1.png` | platform-workflows release v1 | done |
| 04 | `img/t2-05-step-04-matrix-jobs.png` | payments-api run graph: three test legs (22, 24, 26), then build | done |
| 05 | `img/t2-05-step-05-run-summary-artifact.png` | orders-api run Summary: Artifacts, orders-api-&lt;sha7&gt; | done |
| 05 | `img/t2-05-step-05-caches-page.png` | orders-api > Actions > Caches: the build cache entry | done |
| 05 | `img/t2-05-step-05-report-job-output.png` | report job log: `T205-OUTPUT artifact=orders-api-…` | done |
| 07 | `img/t2-05-step-07-set-up-job-image.png` | build job > Set up job: Runner Image, ubuntu-24.04, version 20261129.29.1 | done |
| 07 | `img/t2-05-step-07-job-summary-table.png` | run Summary: the job summary table | done |
| 08 | `img/t2-05-step-08-callers-green.png` | orders-api run history: green on @v1, red on @main, green again | done |
| 09 | `img/t2-05-step-09-new-workflow-template.png` | Actions > New workflow: Brightwell service CI, by the org | done |
| 10 | (none) | Re-run jobs > Re-run failed jobs | not shown: needs a run with a failed job; the lab's failures stop at startup, before any job runs |
| break | `img/t2-05-step-break-orders-red.png` | break-it: orders-api on @main, startup failure, the "Invalid input" annotation | done |
| break | `img/t2-05-step-break-payments-green.png` | break-it: payments-api on @v1, still green | done |
| 11 | `prove-azure-pipelines.ps1` | Azure DevOps Library and Required template check | run live 2026-12-27 ([G11](#g11)) |
| ai | (none) | Copilot Chat draft next to the review checklist | on recording day, from your own Copilot session |

---

<a id="g-scripts"></a>
## What the scripts show (no clicks)  (steps 1, 4, 8, break-it)

**Step 1 · drift report** (`scripts/drift-report.ps1`, read-only): every workflow file in the org, sorted into callers,
the reusable workflow, a test file and the pasted copy. legacy-cart is the copy, and it's flagged three ways.

![drift-report.ps1 output: legacy-cart flagged RETIRED macos-14, DEPRECATED ubuntu-22.04, FLOATING ubuntu-latest, write-all](img/t2-05-step-01-drift-report.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

**Step 4 · matrix:** payments-api asks for three Node versions; the reusable workflow fans out one test job per
version, then builds once. Open a run → the matrix box → **Show all jobs**.

![payments-api run graph: build / test (22), (24), (26), then build / build](img/t2-05-step-04-matrix-jobs.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

**Step 8 · callers on the tag:** orders-api's run history tells the whole episode: green on `@v1`, two reds after the
switch to `@main` (break-it), green again after the restore.

![orders-api Actions list: green, red, red, green](img/t2-05-step-08-callers-green.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

**Break-it:** the caller on `@main` doesn't even start. The Summary page's **Annotations** box names the line and the
reason: `Invalid input, node-versions is not defined in the referenced workflow`.

![orders-api run: Startup failure with the Invalid workflow file annotation](img/t2-05-step-break-orders-red.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

Same change, same minute: payments-api, still on `@v1`, never saw it.

![payments-api run on v1: Success](img/t2-05-step-break-payments-green.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

---

<a id="g2"></a>
## G2 · Let other repos call a private reusable workflow  (step 2)

Needed only if you set `Visibility = 'private'` or `'internal'` in config. Public repos can be called by anyone.

**Click path:** your org → **platform-workflows** repo → **Settings** (top tabs) → left menu **Actions** → **General**
→ scroll to **Access** → choose **Accessible from repositories in the '<org>' organization** → **Save**.

On a **public** repo (the lab's default) the **Access** section isn't there at all; that's expected.

**Where it lives:** repository settings → Actions → General → Access.
**Same thing as code:** `scripts/deploy.ps1` step 2, `PUT repos/{org}/{repo}/actions/permissions/access` with
`access_level = organization`.

The release that callers pin to:

![platform-workflows release v1, first stable contract, tag v1](img/t2-05-step-02-release-v1.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

<a id="g5"></a>
## G5 · See the cache, the artifact and the output  (step 5)

**Artifact:** caller repo (orders-api) → **Actions** tab → the latest **CI** run → the run **Summary** page → scroll to
**Artifacts**. The name is `orders-api-<7-char SHA>`.

**Output reaching the caller:** same run → the **report** job → its step log prints `T205-OUTPUT artifact=…`.

**Cache:** caller repo → **Actions** tab → left menu, under **Management**, **Caches**. Run CI twice: the second build
log says `cache hit`.

**Where it lives:** Actions tab of the repo that ran the workflow (the caller, not platform-workflows).

![orders-api run Summary with the Artifacts section: orders-api-7698482](img/t2-05-step-05-run-summary-artifact.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

![report job log: T205-OUTPUT artifact=orders-api-7698482](img/t2-05-step-05-report-job-output.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

![orders-api Caches page: one build-Linux-ubuntu-24.04 cache on main](img/t2-05-step-05-caches-page.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

**Same thing as code:** `scripts/verify.ps1` step 5 (artifacts API, caches API, the report job's log).

<a id="g7"></a>
## G7 · Which runner image built this?  (step 7, clue one in the video)

**Click path:** caller repo → **Actions** → a run → click a job (e.g. **build / build**) → expand the first step,
**Set up job** → look for the **Runner Image** lines (image name and version).

Then the run **Summary** page: the job summary table repeats it (`runner label`, `ImageOS`, `ImageVersion`, OS).

**Where it lives:** every job's first step. Read it before anything else when a green build misbehaves.
**Same thing as code:** `verify.ps1` step 7 greps the build log for `T205-IMAGE` (PASS/FAIL) and for the Set up job
image lines (INFO, facts A20).

![Set up job expanded: Runner Image, Image ubuntu-24.04, Version 20261129.29.1](img/t2-05-step-07-set-up-job-image.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*
Line 30 (hidden here because it holds the org name) reads `Uses: <org>/platform-workflows/.github/workflows/build-service.yml@refs/tags/v1 (<commit>)`:
the run records exactly which version of the shared workflow it used.

![run Summary: job summary table with runner label, image version, OS, Node versions, artifact](img/t2-05-step-07-job-summary-table.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

<a id="g9"></a>
## G9 · The org template on the "New workflow" page  (step 9)

**Click path:** any repo in the test org → **Actions** tab → **New workflow** (if the repo already has workflows) →
**Brightwell service CI**, marked **By <org>**, is the first card under **Suggested for this repository** →
**Configure**.

The editor opens with `$default-branch` already replaced by the repo's default branch, and the job already calling
`build-service.yml@v1`. That's the point: repo 201 starts as a caller.

**Where it lives:** the `.github` repo of the org, folder `workflow-templates/`. A private or internal `.github` repo
works for private and internal repos (facts A15).
**Same thing as code:** `deploy.ps1` step 9 publishes it; `verify.ps1` step 9 reads both files back.

![Choose a workflow page: Brightwell service CI by the org, first under Suggested for this repository](img/t2-05-step-09-new-workflow-template.png)
*Captured 2026-12-16 in the lab's test org; org name, username and avatar pixelated. GitHub moves labels now and then.*

<a id="g10"></a>
## G10 · Re-run only what failed  (step 10)

**Click path:** a run with one failed matrix leg → top right **Re-run jobs** ▾ → **Re-run failed jobs** → tick **Enable
debug logging** if you want more detail → **Re-run jobs**.

**Read order when a run fails:** the **annotations** at the top of the Summary page → the failing step's log → **Set up
job** (runner image) → the caller's inputs. A run can be re-run up to 50 times (facts A18).

**Same thing as code:** `gh run rerun <run-id> --failed -R <org>/<repo>`, or `POST /repos/{owner}/{repo}/actions/runs/{run_id}/rerun-failed-jobs`.

<a id="g11"></a>
## G11 · Azure Pipelines version  (step 11)

**The script** does all of this in your **test** project, and runs the tries below. Free, one hosted job at a time:
`./scripts/prove-azure-pipelines.ps1 -Organization https://dev.azure.com/<org> -Project <project>` (add `-WhatIf` first).

![Four pipelines, two refused](img/g11-script.png)

**By hand:**

1. **Repos:** create two repos in one project: `platform-pipelines` (push `azure-pipelines/templates/`, tag `v1`) and `orders-api` (push
   `azure-pipelines/azure-pipelines.yml`, `azure-pipelines/bypass/` and the `service-repos/orders-api` folder).
2. **Variable group:** **Pipelines** (left menu) → **Library** → **+ Variable group** → name `brightwell-build` → add one variable, `TEAM = platform` →
   **Save**. Optional: **Link secrets from an Azure key vault as variables** (Key Vault is taught in FF03).
3. **The check.** On the same page: **Approvals and checks** → **+ Add new** → **Required template**: Azure Repos, repo `platform-pipelines`, ref
   `refs/tags/v1`, path `templates/build-service.yml`:

![Only pipelines that extend this template get the shared values](img/g11-check.png)

   ⚠️ Write the repo **exactly as the pipeline does**. Both repos are in one project, so it's only `platform-pipelines`. We first wrote `<project>/platform-pipelines`,
   and the check refused every pipeline, the good one too ([output](../evidence/azure-pipelines-first-try.txt)).
4. **Pipelines** → **New pipeline** → **Azure Repos Git** → `orders-api` → **Existing Azure Pipelines YAML file** → `/azure-pipelines.yml` → **Run**.
   The first run can ask you to **Permit** the variable group and the template repo.

![The good one: two test jobs, one build, check passed](img/g11-good.png)

5. Now try to get around it. Make a pipeline from each file in `/bypass`:

| Try | What it does | What happened |
|---|---|---|
| `1-no-template.yml` | asks for the shared values without the template | **refused**, before any job started |
| `2-wrong-ref.yml` | the right template, from `main` instead of `v1` | **refused** |
| `3-tests-off.yml` | the right template and tag, with `runTests: false` | **went through, without tests** |

![Refused: 0 checks passed](img/g11-refused.png)
![Allowed: the check passed, and Test was skipped](img/g11-tests-off.png)

   Number 3 isn't a mistake in the check. Our template offers that switch. **Every parameter is a door**: if nobody may skip the tests, take `runTests` out of the template.
   The GitHub version has the same door (`run-tests`).
6. **Turn the nightly schedule off** when you're done: pipeline → **⋮** → **Settings** → **Disabled**. The script does that for you.

![All four runs](img/g11-pipelines.png)

**Where it lives:** Pipelines → Library for the variable group and its checks. Environments and service connections have the same **Approvals and checks** page.

<a id="g-ai"></a>
## G-AI · The Copilot draft and its review  (AI beat)

1. Open **Copilot Chat** (on github.com, the Copilot icon at the top of any page; or in VS Code). The entry point
   moves often: check it on the day (facts A26).
2. Paste the prompt from [`ai-review/README.md`](../ai-review/README.md).
3. Save the answer, unchanged, as `ai-review/copilot-draft.yml`.
4. Review it against the checklist in the same README. Note what it got right, too.
