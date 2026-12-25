# T2·19 · Click-through

Each section has the same number as the script step and the video chip.

> **Screenshots:** from the live run on 2026-12-25 (UTC). Account names, the org name and IDs are pixelated. The portal shows local time, five hours earlier.

---

<a id="g1"></a>
## G1 · Three services  (step 1)

**Where it lives:** App Service, one Linux plan for all three.

1. Azure portal → search **App Services** → **Create** → **Web App** → runtime **Node 24 LTS**, **Linux**, plan **Premium v3 P0V3**. Three times: shop, seats, mailer.
2. Each app → **Settings** → **Environment variables** → add `ROLE`, `SEATS_URL` and `APPLICATIONINSIGHTS_CONNECTION_STRING`.
3. GitHub: repo → **Settings** → **Environments** → `production` and `responder`, both with **Deployment branches**: `main`.

![The resource group](img/g1-group.png)
![Two environments, one rule each](img/g1-env.png)
![deploy.ps1](img/i1-deploy.png)

**As code:** `bicep/modules/apps.bicep`, `scripts/deploy.ps1`.

<a id="g2"></a>
## G2 · See: traces, one alert, one workbook  (step 2)

1. Portal → search **Application Insights** → **Create**, workspace-based. Copy the connection string to the three apps.
2. The code: `app/telemetry.js` starts the OpenTelemetry distro, writes the **version** on every trace, and sets `tracesPerSecond: 0` ← **the one setting** in a small lab.
3. The alert: **Monitor** → **Alerts** → **Create** → **Alert rule** → scope: your Application Insights → signal **Custom log search** → the query in `watch.bicep` →
   **Maximum** of `p95`, greater than **500**, every **5 minutes**.
4. The workbook: Application Insights → **Monitoring** → **Workbooks** → `Velvet Row · tonight`.

![The alert rule](img/g2-rule.png)

**As code:** `bicep/modules/watch.bicep`, `app/telemetry.js`.

<a id="g3"></a>
## G3 · The new release  (step 3)

1. Repo → **Code** → **Commits** → *Show the price on every seat*. Would you have seen it in a review?
2. **Actions** → **deploy**. Green.

![Release 2: one call inside a loop](img/g3-diff.png)
![Green](img/g3-runs.png)
![release.ps1 -Version 2](img/i3-release.png)

> The list also shows our first try: the red run is the push that came before Azure existed.

**As code:** `releases/2/`.

<a id="g4"></a>
## G4 · Five questions  (step 4)

**Click path:** Application Insights → **Monitoring** → **Logs** → close the **Queries hub** → paste a file from `kql/` → **Run**.

1. **Since when?** `1-is-it-real.kql`: a cliff, not a hill.
2. **What changed?** `2-what-changed.kql`: the same pages, by release.
3. **Who is loud, and is that new?** `3-who-is-loud.kql`: look at `since`.
4. **Slow, or just busy?** `4-is-seats-slow.kql`: one call, and calls per page.
5. **Show me one page.** `5-one-page.kql`. Or by hand: **Investigate** → **Performance** → pick an operation → **Drill into… samples** → one sample.

![Question 4: one call got faster, but there are 25 of them](img/g4-logs.png)
![Question 5: one page, as a staircase](img/g4-trace.png)
![Question 1: a cliff](img/i4-look1.png)
![Questions 2 to 4](img/i4-look2.png)

**As code:** `scripts/look.ps1`.

<a id="g5"></a>
## G5 · The alert and the responder  (step 5)

1. Portal → **Monitor** → **Alerts**. The alert says **Fired**. It says that it's slow, not why.
2. Repo → **Actions** → **responder** → **Run workflow**. (A real SRE Agent sees the alert by itself.)
3. **Issues** → *The shop is slow*. Numbers, a proposal, and "waits for a person".
4. Answer it. Ours is **no**, with question 4 as the reason.

![Fired](img/g5-alert.png)

> The second *The shop is slow* is from our first try. It was still open, so the same rule stayed silent. The one at the bottom belongs to T2·08, whose lab is already deleted: nobody is left to close it.

![The incident: a proposal, and a person's no](img/g5-issue.png)
![respond.ps1](img/i5-respond.png)

**As code:** `responder/plan.json` ← **`mode: review`**, `responder/responder.mjs`.

<a id="g6"></a>
## G6 · Break it  (step 6)

See [break-it.md](../break-it.md).

<a id="g7"></a>
## G7 · The fix, and the pipeline's own health  (step 7)

1. **Pull requests** → *One call for all prices*. The text says `Fixes #N`, so the merge closes the incident.
2. **Files changed** → `test/calls.test.js`: more than 3 calls for a page, and the test is red.
3. After the deploy, open the workbook again. A few healthy checks later, the alert says **Resolved**.
4. **Actions** → **deploy** → **Run workflow** → a service that doesn't exist, `posters`. It fails, and **Issues** gets *A deploy to production failed*.

![The pull request](img/g7-pr.png)
![One call instead of 24, and a test that counts](img/g7-files.png)
![One page after the fix: two calls, side by side](img/g7-trace.png)
![The whole evening on one page](img/g7-board.png)
![Resolved](img/g7-resolved.png)
![The pipeline's own alarm](img/g7-alarm.png)
![release.ps1 -Version 3](img/i7-release.png)
![report.ps1](img/i7-report.png)
![verify.ps1](img/i7-verify.png)

**As code:** `releases/3/`, `.github/workflows/alarm.yml`, `tools/pipeline-health.mjs`.

<a id="g8"></a>
## G8 · The real agents  (not run by us, paid)

From Microsoft's documentation, read on 2026-12-24. We have no screenshots of these steps.

**Observability Agent:** Application Insights → **Logs** → **Observability Agent** → ask in plain language: *"Why is the shop slower since 21:00?"* It's billed in credits, and it changes nothing.

**Azure SRE Agent:** set `EnableSreAgent = $true` in `config.local.psd1` and run `deploy.ps1` again, or create one at `sre.azure.com`.
It's billed from that minute until you delete it. Then:

1. Connect Azure Monitor and GitHub.
2. Make an **incident response plan**. **Autonomous is already selected. Choose Review.**
3. Give it the permission level **Reader** first.
4. Run `teardown.ps1` the same day.
