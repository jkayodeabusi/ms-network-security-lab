# T2·08 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against Microsoft Learn and GitHub's docs
(facts.md).

> **Screenshots:** from the live run on 2026-12-24. Account names, the org name and IDs are pixelated.

You can do G1 to G3 by hand instead of with `deploy.ps1`, except the deployment stack: creating one from the portal isn't
supported, so G2 uses the command line for that part.

---

<a id="g1"></a>
## G1 · Two environments  (step 1)

**Where it lives:** in the repo. The release has a machine as its gate. The step that removes data has a person.

**Click path:** repo `tiffinlane-checkout` → **Settings** → **Environments** → **New environment**.
1. `production` → **Deployment branches and tags** → **Selected branches and tags** → add `main`. No reviewer.
2. `database-contract` → the same branch rule, and **Required reviewers** → you (at work: whoever owns the database).

![production: no reviewer, only main can deploy](img/g1-production.png)
![database-contract: a required reviewer, only main can deploy](img/g1-database-contract.png)

**As code:** `scripts/deploy.ps1`, step 1.

<a id="g2"></a>
## G2 · The app, its slot, and the stack  (step 2)

1. Azure portal → search **App Services** → **Create** → **Web App**. Runtime **Node 24 LTS**, **Linux**, plan **Premium v3 P0V3**.
   Basic and Free don't have slots.
2. Open the app → **Deployment** → **Deployment slots** → **Add** → name `staging`, clone settings from production → **Add**.
3. **Settings** → **Identity** → **User assigned** → add `id-t208-checkout`. Then open the **slot** and do it again. Identities don't move in a swap (facts S6).
4. The stack: portal → **Subscriptions** → yours → **Settings** → **Deployment stacks** → `stack-t208`. Look at **Resources** and the deny settings.

![Deployment slots: production and staging](img/g2-slots.png)
![Identity, User assigned: id-t208-checkout](img/g2-identity.png)
![The deployment stack lists the resource group and everything in it](img/g2-stack.png)

```powershell
az stack sub create --name stack-t208 --location westus2 --template-file bicep/main.bicep --parameters "@state/main.parameters.json" --deny-settings-mode denyDelete --action-on-unmanage deleteAll
```

**As code:** `bicep/main.bicep`, `bicep/modules/app.bicep`.

<a id="g3"></a>
## G3 · What counts as warm  (step 3)

**Click path:** the app → **Settings** → **Environment variables** → **App settings** → **Add**. Do it on production **and** on the slot.
1. `WEBSITE_SWAP_WARMUP_PING_PATH` = `/ready`
2. `WEBSITE_SWAP_WARMUP_PING_STATUSES` = `200` ← **the one setting**
3. `SLOT_NAME` = `production` (or `staging`), with **Deployment slot setting** ticked, so it stays where it is.
4. **Apply**, then **Apply** again. The app restarts.

Then **Monitoring** → **Health check** → **Enable** → path `/ready` → **Save**. The portal says this page is moving to **Settings** → **Configuration** (seen 2026-12-24).

![App settings: warm-up path /ready, statuses 200](img/g3-settings.png)
![Health check enabled on /ready](img/g3-health-check.png)

**As code:** `bicep/modules/app.bicep`, `commonSettings` and `warmupGate`.

<a id="g4"></a>
## G4 · The gate says stop  (step 4)

1. Repo → **Actions** → **release** → **Run workflow** → version `2`, and **untick** "Add the new column first".
2. Open the run. Step 3 ends with `GATE: STOP`, the missing column, and `T208-GATE-STOPPED`. The swap step never ran.
3. Open `https://<production host>/version`. Still `1`.

![Run workflow: the build number and the Add the new column first box](img/g4-run-workflow.png)
![Step 3 failed: GATE STOP, orders table has no column total_cents](img/g4-gate-stopped.png)

**As code:** `gates/gate.mjs` decides, with the numbers in `gates/gate.json`.

<a id="g5"></a>
## G5 · The right order  (step 5)

1. **Actions** → **release** → **Run workflow** → version `2`, with "Add the new column first" **ticked**.
2. Read the steps in order: database, staging, gate, swap, watch. The last line is `T208-LIVE-V2`.
3. Portal → the app → **Deployment slots**. To swap by hand: **Swap** → source `staging`, target `production` → check **Source slot changes** →
   **Start Swap**. To go back, do the same again.

![All five steps green, ending in T208-LIVE-V2](img/g5-right-order.png)
![The Swap panel: staging into production](img/g5-swap.png)

**As code:** `.github/workflows/release.yml`.

<a id="g6"></a>
## G6 · Who sees it  (step 6)

1. Portal → **App Configuration** → `appcs-t208-…` → **Feature management** → **Feature flags** → `new-checkout` → **Edit**.
2. **Rollout** → **Audience**: group `staff` at 100, **Default percentage** `5` → **Review + update** → **Update**.
3. Within about 30 seconds, roughly one customer in twenty gets `"checkout":"new"` from `/checkout?user=<name>`.
4. The off switch is the **Enabled** toggle in the list. Try it.

![The new-checkout flag, enabled, with one filter](img/g6-flag-on.png)
![The rollout run: 21 of 400 customers at 5 percent](img/g6-five-percent.png)
![The same flag switched off](img/g6-flag-off.png)

**As code:** `flags/new-checkout.json`, `.github/workflows/rollout.yml`.

<a id="g7"></a>
## G7 · Too early to remove  (step 7)

1. **Actions** → **contract** → **Run workflow**. The first job looks at both slots and finds version 1 in staging: `T208-CONTRACT-REFUSED`.
2. The second job never starts, so nobody is asked to approve something that isn't safe.

![Contract refused: version 1 is still in a slot](img/g7-contract-refused.png)

**As code:** `.github/workflows/contract.yml`.

<a id="g8"></a>
## G8 · Even an Owner can't  (step 8)

**Click path:** portal → resource group `rg-t208-tiffinlane` → `alert-t208-checkout-5xx` → **Delete**. The portal reports a deny assignment.
Then resource group → **Access control (IAM)** → **Deny assignments** shows who made it: the stack.

![The portal refuses the delete and names the stack's deny assignment](img/g8-denied.png)
![The stack's deny settings: Deny delete, nobody excluded](img/g8-stack-deny.png)

Step 9, the break-it, has its own page with screenshots: [break-it.md](../break-it.md).

**As code:** `scripts/deploy.ps1`, `--deny-settings-mode denyDelete`.
