# T2·11 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against GitHub's docs (facts.md).

> **Screenshots:** from the live run on 2026-12-24. Account names and some strings are pixelated. The key you see is GitHub's sample token.
> Use a harmless sample key only. Never paste a real one, not even an old one.

---

<a id="g1"></a>
## G1 · A key in the history  (step 1)

1. Test org → **New repository** → `marigold-payouts` → **Private** → **Create repository**.
2. Commit a file `config/payout.json` with a sample key in it. In the next commit, delete the file.
3. Open the repo's **Code** tab: nothing to see. Open **Commits** → the first of the two commits: there it is.

![One commit adds the key, the next one removes it](img/g1-commits.png)

**As code:** `scripts/deploy.ps1`, step 1.

<a id="g2"></a>
## G2 · Public, with scanning on  (step 2)

**Where it lives:** repo → **Settings** → **Security and quality** (left menu) → **Advanced Security**.

1. Repo → **Settings** → **General** → **Danger Zone** → **Change visibility** → **Change to public**.
2. **Settings** → **Advanced Security** → **Secret Protection** → check that it's on (you see a **Disable** button).
3. In the same section, **Push protection** → switch to **On** ← **the one setting**.
4. Repo → **Security and quality** tab → **Secret scanning** (left menu). Open the alert. It shows the commit, not a file on `main`.
   The tag **Public leak** means: the key was in a public repo.

![Secret Protection and push protection](img/g2-settings.png)
![One open alert](img/g2-list.png)
![The alert, with GitHub's own four steps](img/g2-alert.png)

**As code:** `scripts/deploy.ps1`, step 2.

<a id="g3"></a>
## G3 · Rotate first, close last  (step 3)

1. Make a new key at the company that issued the old one. In the lab, `tools/desk.mjs` plays that company.
2. Put it in **Settings** → **Secrets and variables** → **Actions** → `PAYOUT_KEY`. Never in a file.
3. Turn the old key off. **Try it.** You want a 401.
4. Only now: the alert → **Close as** → **Revoked** → write what you tested in the comment → **Close alert**.

GitHub's alert page now lists the same order: rotate, revoke, check the logs, close as revoked.

![The new key lives in the Actions secret](img/g3-actions-secret.png)
![Closed as revoked, with the test in the comment](img/g3-revoked.png)

Do you need to rewrite the history? Usually not. A dead key in the history is just text. Rewriting is for things you can't change, like personal data.

**As code:** `scripts/rotate.ps1`.

<a id="g4"></a>
## G4 · The refused push  (step 4)

1. Commit a sample key and run `git push`. Read the answer: which key, which commit, which file, which line.
2. Take the key out **of that commit**, not in a new one: `git commit --amend --all`, then push again.
3. Is the key in an older commit? Then change that commit: `git rebase -i <commit>~1`.

**As code:** `scripts/run-moves.ps1`, step 4.

<a id="g5"></a>
## G5 · Your own key format  (step 5)

1. Commit a key in your own format, `mgld_live_…`. The push goes through: GitHub doesn't know it.
2. Open a pull request. The **house-keys** check fails and names the commit, the file and the line.
3. On your own machine, once per clone: `git config core.hooksPath .githooks`. Now the commit stops too.

![The check names the commit, the file and the line](img/g5-log.png)

**As code:** `repos/marigold-payouts/gates/house-keys.mjs`, `patterns.json`, `.github/workflows/house-keys.yml`.

<a id="g6"></a>
## G6 · Wave it through, and find it again  (step 6)

1. Push a sample key. Open the link in the answer, as the same person who pushed.
2. Choose **It's used in tests** → **Allow me to expose this secret** → push again.
3. **Security and quality** → **Secret scanning**: no open alerts. Now type `bypassed:true` in the filter. There it is, already closed.

![The bypass page](img/g4-bypass-page.png)
![No open alerts](img/g6-none-open.png)
![bypassed:true finds it](img/g6-bypassed.png)
![The alert's own history: bypassed, opened, closed](img/g6-alert.png)

**As code:** `scripts/break-it.ps1`. The full story: [break-it.md](../break-it.md).

<a id="g7"></a>
## G7 · A second person  (step 7, paid)

**We haven't run this one.** It needs GitHub Secret Protection on the Team or Enterprise plan.

1. Org → **Teams** → **New team** → `secret-reviewers`, **visible**, at least two people.
2. Repo → **Settings** → **Advanced Security** → **Push protection** → **Who can bypass push protection for secret scanning** →
   **Specific roles or teams** → **Add role or team** → `secret-reviewers` ← **the one setting**.
3. **Custom patterns** → **New pattern** → paste the pattern from `gates/patterns.json` → **Save and dry run**. Read the results →
   **Publish pattern** → then **Enable** push protection for it.
4. **Validity checks** → **Enable**.
5. **Scan for AI-detected secrets** → **Enable**. Leave **Push protection for AI-detected secrets** off until you've set a hard budget: it's a
   preview, and it uses AI credits.

For many repos, do the same once in org → **Settings** → **Advanced Security** → **Configurations**.

**As code:** `security/secret-protection.config.json`, `scripts/enable-secret-protection.ps1`.
