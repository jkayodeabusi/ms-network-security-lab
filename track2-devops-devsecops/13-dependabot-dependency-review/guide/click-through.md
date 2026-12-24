# T2·13 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against GitHub's docs (facts.md).

> **Screenshots:** from the live run on 2026-12-24. Account names, the org name and some version numbers are pixelated.
> The packages in this lab are old on purpose. Never install them.

---

<a id="g1"></a>
## G1 · Alerts, and a private door  (step 1)

**Where it lives:** repo → **Settings** → **Security and quality** (left menu) → **Advanced Security**.

1. **Dependency graph**: on. (On public repos it already is.)
2. **Dependabot alerts** → **Enable**.
3. **Private vulnerability reporting** → **Enable**. People now see **Report a vulnerability** on your repo's **Advisories** page.
4. Leave **Dependabot security updates** off for now. We turn it on in G5.

![Advanced Security: private reporting, dependency graph and alerts are on](img/g1-alerts-on.png)

**As code:** `scripts/deploy.ps1`, step 1.

<a id="g2"></a>
## G2 · Put the list in order  (step 2)

**Where it lives:** repo → **Security and quality** tab → **Dependabot**.

1. The default order is **Most important**: GitHub mixes several signals. `systeminformation` is number 2 here.
2. Type `sort:newest` in the search bar and look for it again. It's number 331 of 333, on the last page.
3. Now type `sort:epss-percentage`. Number 2.
4. Save this one: `is:open scope:runtime epss_percentage:>0.10`. That's today's work.
5. Open the `systeminformation` alert. It has the tag **Transitive**. Who brought it? `npm ls systeminformation --package-lock-only` says: `pm2`.
   It only reads the lock file and installs nothing. (G3 shows the same in the portal.)
6. Look the CVE up in [CISA's catalog](https://www.cisa.gov/known-exploited-vulnerabilities-catalog). It's there since January 2022.

![Default order: systeminformation is second](img/g2-default.png)
![Newest first: it's nowhere near the top](img/g2-newest.png)
![By EPSS: second](img/g2-epss.png)
![Today's list: 10 of 333](img/g2-today.png)
![The alert: high, EPSS 90.675%, transitive](img/g2-alert.png)

**As code:** `tools/rank.mjs`.

<a id="g3"></a>
## G3 · The parts list  (step 3)

**Where it lives:** repo → **Insights** → **Dependency graph** (left menu) → **Dependencies** tab.

1. **Export SBOM** (top right). You get a JSON file in SPDX format.
2. Search it for `AGPL`. `pm2` has that licence. Is that a problem? Ask your legal team, not your developers.
3. Search the list for `relationship:transitive`. On a row, click **···** → **Show paths** to see who brought a package in.

![Dependency graph with Export SBOM](img/g3-graph.png)
![Show paths: who brought it in (picture taken after the update)](img/g3-paths.png)

**As code:** `scripts/deploy.ps1`, step 3, and `tools/licences.mjs`.

<a id="g4"></a>
## G4 · The gate, and a rule for the noise  (step 4)

**The gate:** repo → **Settings** → **Code, planning, and automation** → **Rulesets** → **New ruleset** → **New branch ruleset**.

1. Name `dependency-gate` → **Enforcement status**: **Active** → **Add target** → **Include default branch**.
2. **Require a pull request before merging**.
3. **Require status checks to pass** → **Add checks** → `dependency-review` ← **the one setting**, and `test`.
4. **Create**.

**The noise (portal only: we found no API for these rules on 2026-12-24):** **Settings** → **Advanced Security** → **Dependabot rules**.

5. The preset **Dismiss low-impact alerts for development-scoped dependencies** is on by default for public repos. It closed 30 alerts here.
6. **New rule** → name `dev-until-patch` → target: scope **development** → **Dismiss alerts** → **Until patch is available** → **Create rule**. (Optional. The script doesn't make this rule.)

![The ruleset: pull request and status checks required](img/g4-ruleset.png)
![Dependabot rules: two presets](img/g4-rules.png)
![A new rule. Read the small text under "Open a pull request"](img/g4-newrule.png)

**As code:** `security/dependency-gate.json`, and `.github/dependency-review.yml` for what the check refuses.

<a id="g5"></a>
## G5 · One big update  (step 5)

1. **Settings** → **Advanced Security** → **Dependabot security updates** → **Enable**.
2. Look at **Pull requests**. With `groups` in `.github/dependabot.yml` you get one for many packages. Ours had 22 updates.
   Open its check: **red**. One of the new versions has a critical hole of its own.
3. Our own update, with the newest version of everything. First try: **refused**. The new `pm2` still has the AGPL licence.
4. Add the exceptions: the package, the reason, who said yes. Second try: green.
5. Back to the alerts. After a few minutes: 5, all moderate. Dependabot has closed its own pull requests.

![Dependabot's own update is refused](img/g5-dependabot-refused.png)
![Our update is refused for two licences](img/g5-licence.png)
![Five alerts left](img/g5-after.png)

**As code:** `scripts/gate.ps1`, step 5.

<a id="g6"></a>
## G6 · Two newcomers  (step 6)

1. Open the pull request **Route rules: add jsonpath-plus**. The check is red. Click **Details** and read the summary: critical.
2. Open **Read scanned waybills: add mupdf**. No hole in it. The licence is the problem.
3. Look for the merge button on both.

![The assistant's package: critical](img/g6-assistants-package.png)
![The colleague's package: wrong licence](img/g6-colleagues-package.png)

**As code:** `scripts/gate.ps1`, step 6.
