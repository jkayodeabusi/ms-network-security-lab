# T2·14 · Click-through

Each section has the same number as the script step and the video chip. The labels are from our live run on 2026-12-24.

> **Screenshots:** account names, the org name and some branch names are pixelated.
> We ran the scripts first, so the pictures show the finished settings. Pictures with a dark background are the scripts' own output.

---

<a id="g1"></a>
## G1 · Who goes first  (step 1)

1. Your org → **Repositories**. For each repo you want to know: which language, who owns it, when was the last push, does it have tests, does it have its own scan?
2. 1,400 rows by hand? No. This step is a script.
3. The rules: archived repos get no scan. A repo with its own scan gets a conversation. The pilot is 20 busy repos with tests, **one per team**. Then waves of 200. Repos where nobody
   pushed for half a year come last.

![The six repos, sorted, and step 2](img/i1-deploy.png)

**As code:** `tools/waves.mjs`.

<a id="g2"></a>
## G2 · Prevention for everybody, and a security team  (step 2)

**The team:** org → **Settings** → **Access** → **Organization roles** → **Role assignments** → **Assign role**.

1. Pick the team → role **Security manager** → assign. Members can read every repo and manage every alert. They can't push code.

![The team has the role](img/g2-role.png)

**The switches:** org → **Settings** → **Security and quality** → **Advanced Security** → **Configurations** → **New configuration**.

2. Name `brackenfold-1-prevent`. Turn on: dependency graph, Dependabot alerts, secret scanning, **Push protection**, private vulnerability reporting.
   **Code scanning → Default setup: Not set.** Not today.
3. Under **Code scanning** → **Prevent direct alert dismissals** → **Enabled**.
4. **Policy** → **Enforce configuration** → **Enforce** ← **the one setting**.
5. Leave the default for new repos alone in this lab. At work, that's where you want it.
6. **Save configuration**. Then, on the tab **Repositories**: tick the six repos → **Apply configuration**.

![Two configurations. The six repos have moved on to the second](img/g2-configs.png)

**As code:** `security/1-prevent.json`.

<a id="g3"></a>
## G3 · Scanning, wave by wave  (step 3)

1. A second configuration, `brackenfold-2-scan`: the same, plus **Code scanning → Default setup → Enabled with advanced setup allowed**. A team with its own scan keeps it.
2. Tab **Repositories** → tick one wave → **Apply configuration** → `brackenfold-2-scan`. Tomorrow, the next wave.

![The second configuration](img/g2-config-edit.png)
![Six repos, enforced. The others in this org are untouched](img/g3-repos.png)

3. Open one repo → **Settings** → **Advanced Security**. The blue line says that some settings are blocked by administrators. The switches are gone.
4. In `brackenfold-kiosk`, look at **CodeQL analysis**: **Advanced setup**. That's the team's own workflow, and it's still there.
5. **Security and quality** tab → **Code scanning**: the first alerts.

![A repo admin sees this](img/g3-enforced.png)
![The kiosk team keeps its own scan](img/g3-kiosk.png)
![The first alerts](img/g3-alerts.png)
![The scripts' own words](img/i3-scan.png)

**As code:** `scripts/scan.ps1`, `security/2-scan.json`.

<a id="g4"></a>
## G4 · One class, an owner, a date  (step 4)

**With GitHub Team or Enterprise, and Code Security:** org → **Security and quality** tab → **Campaigns** → **Create campaign**. Pick a template or a filter, 1,000 alerts at most. Add a manager, a due date and a contact link.
We couldn't take pictures of that: on a Free org the page answers 404.

**Without it:** in each repo with the alert:

1. Open the alert → **Assignees** (right side) → pick a person.
2. **Issues** → **New issue**. Title: the name of the campaign and the date. Text: one page, the same for everybody: what the bug is, how to fix it, two fixes that look right and aren't.

![The issue. The same page in every repo](img/g4-issue.png)

**As code:** `scripts/campaign.ps1 -Phase Start`, `campaign/GUIDE.md`. The paid request: `scripts/paid-campaign.ps1`.

<a id="g5"></a>
## G5 · Drafts, and one test  (step 5)

1. Open the alert → **Generate fix**. Copilot Autofix explains its idea and shows a diff. Commit it to a **new branch** and open a pull request.
2. Add `stay-inside.test.js` to the same pull request. It's the same file in every repo.
3. Read the diff. Then read the checks: `tests` **and** `CodeQL`. Merge only if both are green.
4. In our run, two drafts were red. The tests were fine, CodeQL wasn't convinced. We put the shared fix on those.

![The alert, with the draft](img/g4-alert.png)
![Green tests, red CodeQL. The fix is right, and it stays out](img/g5-red-pr.png)
![Another draft](img/g5-diff.png)
![Everything green](img/g5-green-pr.png)

5. After the merge, don't touch the alert. It closes itself, as **fixed**.

![Closed as fixed](img/g5-fixed.png)
![Four drafts, two accepted](img/i4-campaign.png)
![After the repair: four fixed, none dismissed](img/i5-repair.png)

**As code:** `scripts/campaign.ps1`, `campaign/repo/test/stay-inside.test.js`, `fixes/stay-inside`.

<a id="g6"></a>
## G6 · A gate for new alerts  (step 6)

**Where it lives:** repo → **Settings** → **Rulesets** → **New ruleset** → **New branch ruleset**. (Once for the whole org: GitHub Team or Enterprise.)

1. Name `new-alerts-gate` → **Active** → **Add target** → **Include default branch**.
2. **Require a pull request before merging**.
3. **Require code scanning results** → **CodeQL** → Security alerts: **High or higher** · Alerts: **Errors** ← **the one setting**.
4. **Create**.

![The rule](img/g6-ruleset.png)

5. `brackenfold-rooms` still has an old alert. Open a pull request with a normal change: it gets in.
6. Open one with a new hole of the same class: it's refused.

![A new hole, found in the pull request](img/g6-refused.png)
![The scripts' own words](img/i6-gate.png)

**As code:** `security/new-alerts-gate.json`, `scripts/gate.ps1`.

---

**Step 7** is in [break-it.md](../break-it.md). At the end, `verify.ps1` reads everything back:

![verify.ps1](img/i8-verify.png)
