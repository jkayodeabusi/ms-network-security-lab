# T2·15 · Click-through

Each section has the same number as the script step and the video chip. The labels are from our live run on 2026-12-24.

> **Screenshots:** account names, the org name and photos are pixelated. Pictures with a dark background are the scripts' own output.
> Defender needs time. Our risk levels were still empty after 8 hours, and there after two and a half days.

---

<a id="g1"></a>
## G1 · Ship with an address on the image  (step 1)

1. `./scripts/deploy.ps1`. Three repos, a registry and two running apps.
2. In each repo: **Security and quality** → **Code scanning** → open the alert. By severity, this is the worst one. It has never been shipped:

![Critical, in a repo that runs nowhere](img/g1-alert.png)
![Step 1, second start](img/i1-deploy.png)

3. Where's the address? Azure portal → **Container Apps** → `quillon-watch` → **Containers** → the image. The label itself is in the image, and `map.ps1` reads it from the registry.

**As code:** `repos/quillon-watch/.github/workflows/ship.yml`, lines 36 to 38. One setting: `org.opencontainers.image.source`.

<a id="g2"></a>
## G2 · Connect Defender for Cloud  (step 2)

**Before you start:** you're an **owner** of the GitHub organization, and **Contributor** or more on the subscription.

**The plan (paid after 30 free days):** `./scripts/connect.ps1 -EnablePlan`. By hand: Azure portal → search **Microsoft Defender for Cloud** → left menu **Management** →
**Environment settings** → your subscription → **Defender CSPM** → **Settings** → turn on **only** what you need → **Continue** → **Save**.

> Azure may switch on more than you asked for. Open **Settings** again and look.

**The connection, by hand only.** The first time needs a person, because GitHub asks you for permission.

1. **Microsoft Defender for Cloud** → **Management** → **Environment settings** → **Add environment** → **GitHub**.

![Add environment](img/g2-menu.png)

2. **Account details**: a name with 20 characters at most, the subscription, the resource group, a region. **Next: select capabilities**.

![The name and the place](img/g2-details.png)

3. **Select capabilities**: Defender CSPM **On**. It scans the code without a workflow. The page says "Free during preview". **Next: configure access**.

![Agentless scanning](img/g2-plan.png)

4. **Authorize** → GitHub opens → read the list → **Authorize Microsoft Security DevOps**.

![This only says who you are](img/g2-authorize.png)

5. **Install** → GitHub opens → pick the **test organization**, not your own account.

![Pick the test organization](img/g2-install.png)

6. **Only select repositories** → the three `quillon` repos → **Install** ← **the one setting**. Look at what the app may do before you press it:

![Read the list](img/g2-permissions.png)
![Three repos, not all](img/g2-three.png)

7. Back in Azure: **Authorized** and **Installed**, both green. **All existing organizations** → **Next**.

![Both green](img/g2-access.png)

8. **Review and generate** → **Create**.

![Check it once more](img/g2-review.png)

**If "Installation is mandatory" stays there:** the window was open too long, and Azure missed GitHub's answer. Don't uninstall. Open the app in GitHub (org → **Settings** →
**Installed GitHub Apps** → **Configure**), change the repo selection, **Save**. That sends the answer again. The same for **Authorize**: press it again.

![What the script reads back](img/i2-connect.png)

**As code:** `scripts/connect.ps1` turns the plan on and reads everything back.

<a id="g3"></a>
## G3 · What runs, and where it came from  (step 3)

1. **Ship both apps again.** Images that were built before you connected have limited support: in each repo → **Actions** → **ship** → **Run workflow**.
2. **Microsoft Defender for Cloud** → **Cloud Security** → **DevOps security**. The three repos are there. The zeros are normal for the first hours.

![Connected. Nothing scanned yet](img/g3-connected.png)

3. Our own map doesn't have to wait:

![Two apps run. One is on the internet](img/i3-map.png)

4. The same news on GitHub: org → **Packages** → **Linked artifacts**.

![What runs, and its risks](img/g3-artifacts.png)

5. Come back later: **Microsoft Defender for Cloud** → **General** → **Cloud Security Explorer**. Select resource types: **Container Images** → **+** → condition **Pushed by** → **Code repositories** → **Search**.
   Four images, and each one points to its own repo:

![Defender found the repo of every image](img/g3-pushed-by.png)

6. Now the other question. Resource type **Azure Container Apps** → **Search**: both apps are there. Add **+** → **Validated Exposure to the Internet** → **Search**:

![One of these apps is on the internet. Defender doesn't know](img/g3-no-internet.png)

   `quillon-watch` **is** on the internet. Microsoft's [list of resources it checks for exposure](https://learn.microsoft.com/en-us/azure/defender-for-cloud/internet-exposure-analysis) has Kubernetes under "Containers", not Container Apps (read on 2026-12-27).

**As code:** `scripts/map.ps1` and `ship.yml`, lines 49 to 61.

<a id="g4"></a>
## G4 · The same alerts, in two orders  (step 4)

1. Open the alert in `quillon-watch`. On the right: **Runtime risks**: internet-exposed, sensitive-data ← **that's the reason, where the developer sees it**.

![High, and exposed](img/g4-alert.png)

2. In the organization's list of alerts, GitHub has filters for this: `has:deployment` and `runtime-risk:internet-exposed`.
3. The same ranking on 12,000 made-up alerts:

![Made-up data](img/i4-sample.png)

4. **Microsoft Defender for Cloud** → **General** → **Recommendations** → search `quillon-`. About three hours after we switched the plan on, all three code holes were there, and every row said **Not evaluated**:

![Found, but not judged](img/g4-recs.png)
![Ours: no risk level, no risk factors, no attack path](img/g4-rec-detail.png)

5. Two and a half days later, the same page had risk levels: **0 critical, 0 high, 8 medium, 47 low**. The eight are package updates in our images:

![Package updates come first](img/g4-risk.png)

6. Search `user-controlled`. Our open hole on the public site: **Low**. No risk factors, no attack path, and under **Graph**: "No relevant graph context found".

![Open, on the internet, and Low](img/g4-risk-detail.png)

   All three code holes got the same answer: Low. The one on the internet, the one inside, and the one that runs nowhere. So don't read "Low" as "safe" before you've checked what Defender could see.

**As code:** `tools/rank.mjs`, line 25.

<a id="g5"></a>
## G5 · To the owner, with the reason  (step 5)

1. `./scripts/fix.ps1 -Phase Start` opens the issue, with the reason in it:

![Number 3 by severity, number 1 by where it runs](img/g5-issue.png)

2. Copilot Autofix writes the draft as a pull request, and our test is added. **Files changed** → read it. The visitor's words go in as data now, not as part of the question:

![The draft and our test](img/g5-draft.png)
![Seven checks passed. A person still decides](img/g5-pull.png)

3. `./scripts/fix.ps1 -Phase Merge`. It waits until the new image is the one that runs, then we ask the site again:

![Merged commit = running commit. The search gives nothing away](img/i5-fix.png)
![Fixed, not dismissed](img/g5-fixed.png)

4. `./scripts/verify.ps1` reads everything back:

![12 PASS, 0 FAIL](img/i5-verify.png)

**As code:** `scripts/fix.ps1`. The owner comes from `.github/CODEOWNERS` in the repo.

<a id="g6"></a>
## G6 · Infrastructure is code too  (step 6)

1. `./scripts/infra-pr.ps1` opens a pull request: "Quick fix: let everybody read the posters".
2. The pull request → **Files changed**. The answer is on the line itself:

![On the line](img/g6-lines.png)
![Four new findings. Closed, not merged](img/i6-infra.png)

**As code:** `repos/quillon-watch/.github/workflows/infra-scan.yml`, lines 19 to 26. One setting: `tools`.

<a id="g7"></a>
## G7 · Break it  (step 7)

See [break-it.md](../break-it.md).

<a id="g8"></a>
## G8 · Teardown

1. `./scripts/teardown.ps1`. It turns the paid plan off, reads that back, and deletes the resource group. The connector goes with it.
2. By hand: GitHub → org → **Settings** → **Installed GitHub Apps** → **Microsoft Security DevOps** → **Uninstall**, if you don't need it any more.
3. Azure → your subscription → **Access control (IAM)** → **Role assignments** → search **Defender**. Switching the plan on added **six roles** to our subscription. We removed them by hand, after the plan was off.

![Read back: nothing is left](img/i8-teardown.png)
