# T2·02 · Click-through

Each section has the same number as the script step and the video chip. Screenshots are from the live run on 2026-12-24 in
a GitHub Free test org, with the org name hidden. Steps 6 and 10 weren't run (paid plan, Azure DevOps), so they have none.

---

<a id="g1"></a>
## G1 · Teams and the repo  (step 1)

**Click path:** org → **Teams** → **New team** (`t202-payments-owners`, `t202-developers`, visible). Then the repo →
**Settings** → **Collaborators and teams** → give both teams **Write**. Code owners without write access are ignored.

<a id="g2"></a>
## G2 · CODEOWNERS  (step 2)

**Where it lives:** `.github/CODEOWNERS` on the **base branch** (facts O1).
1. Repo → **Add file** → **Create new file** → `.github/CODEOWNERS`.
2. Broad line first, strict lines below. Include `/.github/`, so the file guards itself.
3. Open the file on GitHub: it says whether the file is valid.

![CODEOWNERS on main, marked valid](img/t2-02-step-02-codeowners.png)
*Captured 2026-12-24. Labels move; look for the same setting names.*

<a id="g3"></a>
## G3 · Branch and tag rulesets  (step 3)

**Click path:** repo → **Settings** → under "Code, planning, and automation" **Rulesets** → **Rulesets** → **New ruleset** →
**New branch ruleset**.
1. Name `main-protection`; enforcement **Active**; leave the **Bypass list** empty.
2. **Target branches** → **Add a target** → **Include default branch**.
3. Tick: Restrict deletions · Require linear history · Block force pushes · **Require a pull request before merging**
   (1 approval; dismiss stale approvals; code owner review; approval of the most recent push; conversation resolution; squash).
4. **Create**. Then **New tag ruleset** for `v*`: restrict updates, restrict deletions, block force pushes.

**Same thing as code:** `apply-rulesets.ps1` with `rulesets/main-protection.json` and `release-tags.json`.

On our run GitHub had also ticked **Require an additional approval for unattributed Copilot pull requests**, which isn't in our JSON. Leave it on.

![main-protection: active, empty bypass list, code owner review](img/t2-02-step-03-ruleset.png)
*Captured 2026-12-24. Labels move; look for the same setting names.*

<a id="g4"></a>
## G4 · The required check  (step 4)

In the same ruleset: **Require status checks to pass** → add `test` → choose **GitHub Actions** as the source.
GitHub only suggests checks it has already seen, so let the workflow run once first.

<a id="g5"></a>
## G5 · Merge queue  (step 5)

1. New branch ruleset `main-merge-queue` on the default branch → **Require merge queue** → method **Squash and merge**;
   only merge non-failing pull requests.
2. Check that `ci.yml` has `merge_group:` under `on:`.
3. To watch it work: open a PR, approve it from the **second account**, choose **Merge when ready**, then open the queue.

![Require merge queue and its settings](img/t2-02-step-05-queue.png)
*Captured 2026-12-24. Labels move; look for the same setting names.*

<a id="g6"></a>
## G6 · Org ruleset and push rules  (step 6, optional, paid plans)

Org → **Settings** → **Repository** → **Rulesets**. Start in **Evaluate** (Enterprise), read the insights for two weeks,
then switch to **Active**. An org ruleset touches **every** repo it targets. Merge queue can't be set here (facts R10).

**As code:** `EnableOrgRuleset` and `EnablePushRules` in `config.psd1`.

<a id="g7"></a>
## G7 · Try to break it  (step 7)

Run `prove-rules.ps1`, then open the PR it leaves behind. The merge box lists each reason it's blocked.

![Pull request blocked: code owner review required, test failing](img/t2-02-step-07-blocked-pr.png)
*Captured 2026-12-24. Labels move; look for the same setting names.*

The force-push, refused (`break-it.ps1 -Phase After`):

![GitHub refuses the force-push to main](img/t2-02-step-08-refused.png)
*Captured 2026-12-24. Labels move; look for the same setting names.*

<a id="g9"></a>
## G9 · Who got around the rules  (step 9)

**On any plan:** `bypass-audit.ps1` reads the rule-suites API. It worked on our Free org.
**On Enterprise:** repo → **Settings** → **Rulesets** → **Insights** → filter on **Bypass**. On a Free org that page only offers an Enterprise trial.

![The bypass and the restore, both on record](img/t2-02-step-09-audit.png)
*Captured 2026-12-24. Labels move; look for the same setting names.*

<a id="g10"></a>
## G10 · Azure Repos  (step 10, optional)

1. Project → **Repos** → **Branches** → `main` → **⋯** → **Branch policies**.
2. Minimum number of reviewers 1 · requestors can't approve their own changes · reset votes on new changes · comments must be
   resolved · squash only · **Build validation**.
3. **Branch security**: nobody has *Bypass policies when pushing*, *Bypass policies when completing pull requests* or
   *Force push* set to **Allow**.

**As code:** `azure-repos-policies.ps1` does item 2. Item 3 is by hand.

<a id="g11"></a>
## G11 · A secret got in  (step 11)

1. **Revoke or rotate it.** Check its last use.
2. Decide whether a rewrite is still worth it. Usually it isn't (facts D1).
3. If it is: `git-filter-repo` 2.47 or later with `--sensitive-data-removal`, lift the force-push rule for that moment only,
   push, put the rule back with `apply-rulesets.ps1`, and ask everyone to clone again.
4. Turn on push protection so the next one never lands: T2·11.
