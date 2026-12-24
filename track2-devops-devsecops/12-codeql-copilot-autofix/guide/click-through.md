# T2·12 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against GitHub's docs (facts.md).

> **Screenshots:** they come from the first live run, which hasn't happened yet. Labels will be checked against the live pages then.
> The app is broken on purpose. Scan it, test it, never host it.

---

<a id="g1"></a>
## G1 · Turn CodeQL on  (step 1)

**Where it lives:** repo → **Settings** → **Security and quality** (left menu) → **Advanced Security** → **Code Security** → **CodeQL analysis**.

1. **For most repos:** **Set up** → **Default** → **Edit**, choose the **Extended** query suite → **Enable CodeQL**. You're done.
2. **For this lab:** **Set up** → **Advanced**. GitHub opens a workflow file. Ours adds our own query, a second scanner and a list of languages.
3. **Only one of the two.** While default setup is on, GitHub rejects CodeQL results from your own workflow. To move over:
   **Switch to advanced** → **Disable CodeQL**.

**As code:** `repos/ellery-portal/.github/workflows/codeql.yml`.

<a id="g2"></a>
## G2 · Read an alert  (step 2)

**Where it lives:** repo → **Security and quality** tab → **Code scanning** (left menu).

1. Open **Database query built from user-controlled sources**. Look at the two labels: the severity, and the rule ID `js/sql-injection`.
2. Click **Show paths**. Read it from top to bottom: where the name comes in, and where it does harm.
3. Back to the list. **Old records lookup built from a web request** comes from our own query. **Table readable by every database user** comes from
   another tool, `ellery-grants`.

**As code:** `scripts/deploy.ps1`, step 2.

<a id="g3"></a>
## G3 · Ask for a fix  (step 3)

1. Open the SQL injection alert → **Generate fix** at the top of the page.
2. Read the text, then read the diff. Which line changed? Did it only change what it should?
3. **Create PR with fix**. GitHub makes a branch and a **draft** pull request.

No button? Autofix supports part of CodeQL's queries, on the default branch. It never supports other tools.

**As code:** `scripts/fixes.ps1`, step 3.

<a id="g4"></a>
## G4 · Let two tests decide  (step 4)

1. In that pull request, add `test/odd-names.test.js`: a strange but real name, and the attack.
2. Look at **Checks**: the tests must be green **and** the alert must be gone. One of the two isn't enough.
3. Do the same with `fixes/strip-quotes` and `fixes/old-cleaner`. Each one gets something wrong.
4. **Ready for review** → a person who knows the page approves → **Squash and merge**.

**As code:** `scripts/fixes.ps1`, step 4, and `-Phase Merge`.

<a id="g5"></a>
## G5 · Dismiss with a reason  (step 5)

1. Fix what's wrong first: the lookup and the permits table.
2. Open the last alert, **holidays**. It's correct, and it's fine: the table is meant to be public.
3. **Dismiss alert** → **Won't fix** → write one sentence that a stranger can check → **Dismiss alert**.
4. Repo → **Settings** → **Advanced Security** → **Code Security** → **Prevent direct alert dismissals** makes a second person agree.
   We haven't run this one.

**As code:** `scripts/triage.ps1`, step 5.

<a id="g6"></a>
## G6 · The gate  (step 6)

**Where it lives:** repo → **Settings** → **Code, planning, and automation** (left menu) → **Rulesets** → **Rulesets**.

1. **New ruleset** → **New branch ruleset** → name `code-scanning-gate` → **Enforcement status**: **Active**.
2. **Target branches** → **Add target** → **Include default branch**.
3. **Branch protections** → **Require a pull request before merging**.
4. **Require code scanning results** → **Add tool** → `CodeQL`, and again → `ellery-grants`.
5. For each tool: **Alerts**: **Errors** · **Security alerts**: **High or higher** ← **the one setting**.
6. **Create**.

**As code:** `security/code-scanning-gate.json`, `scripts/triage.ps1`, step 6.
