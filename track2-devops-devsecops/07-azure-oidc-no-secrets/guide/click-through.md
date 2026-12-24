# T2·07 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against GitHub's docs and
Microsoft Learn (facts.md) and against the live pages during the run on 2026-12-24.

> **Screenshots:** from our own run on 2026-12-24. The org name, account names and every ID are boxed out.

You can do G1 to G4 by hand instead of with `deploy.ps1`. Both end in the same place, and `verify.ps1` reads it back.

---

<a id="g1"></a>
## G1 · The gate  (step 1)

**Where it lives:** the environment belongs to **one repo**. Its rules don't follow the name to another repo.

**Click path:** repo `fernmoor-claims-assistant` → **Settings** → **Environments** → **New environment** → `production` → **Configure environment**.
1. **Required reviewers** → add yourself (at work: a team). Turn on **Prevent self-review** at work, not in a one-person lab.
2. **Wait timer** → `1` minute (at work: 5 or more) → **Save protection rules**.
3. **Allow administrators to bypass configured protection rules** → **off**. By hand only: the script doesn't set this one.
4. **Deployment branches and tags** → **Selected branches and tags** → **Add deployment branch or tag rule** → `main`.
   Don't pick "Protected branches only" unless a branch really is protected: with none, every branch can deploy (facts N4).

![The production environment: a required reviewer, a one-minute wait timer, admin bypass off, and only main can deploy](img/g1-environment.png)

**As code:** `scripts/deploy.ps1`, step 1.

<a id="g2"></a>
## G2 · The identity and its guest list  (step 2)

**Click path:** Azure portal → search **Managed Identities** → **Create** → resource group `rg-t207-fernmoor`, name `id-t207-deploy-prod`.

First, get the exact subject from GitHub. Don't type it from memory (facts O4):

```powershell
gh api repos/<your-test-org>/fernmoor-claims-assistant/actions/oidc/customization/sub --jq .sub_claim_prefix
```

Then open the identity → **Settings** → **Federated credentials** → **Add credential**.
1. Scenario: **Configure a GitHub issued token to impersonate this managed identity and deploy to Azure**.
2. **Organization** and **Organization ID**, **Repository** and **Repository ID**, entity **Environment**, value `production`. Both IDs are
   in the prefix from the command above, after each `@`.
3. **Check the subject it shows.** It must be the prefix from the command above plus `:environment:production`, IDs included. If it
   isn't, edit it. Azure saves a wrong subject without a warning (facts E3).
4. Name it `github-claims-assistant-production` → **Add**.

![The federated credential: organization and repository with their IDs, entity Environment, value production](img/g2-credential.png)

Later, open **Azure role assignments** on the same identity. Two rows: one vault, one app. Nothing on the resource group.

![The deploy identity has two roles: Key Vault Secrets User on the pipeline vault and Container Apps Contributor on one app](img/g2-roles.png)

**As code:** `bicep/modules/identity.bicep`.

<a id="g3"></a>
## G3 · Two vaults  (step 3)

**Click path:** search **Key vaults** → **Create**. Make one for the app and one for the pipeline, both with
**Azure role-based access control**. In each: **Access control (IAM)** → **Add role assignment** → **Key Vault Secrets User**:
- app vault → `id-t207-claims-assistant` only
- pipeline vault → `id-t207-deploy-prod` only

![App vault: only the app identity has Key Vault Secrets User](img/g3-app-vault.png)

![Pipeline vault: only the deploy identity has Key Vault Secrets User](img/g3-pipeline-vault.png)

The **Owner** row is you, inherited from the subscription. Owner can manage the vault, but it doesn't let you read the secrets.

The names in Bicep end in a random-looking suffix, because vault names are unique across Azure. **As code:** `bicep/modules/vaults.bicep`.

<a id="g4"></a>
## G4 · The app holds a pointer  (step 4)

**Click path:** search **Container Apps** → `ca-claims-assistant` → **Security** → **Secrets**. `ai-endpoint` is a **Key Vault
reference** with the app's identity next to it. Then **Access control (IAM)** → **Role assignments**: `id-t207-deploy-prod` has
**Container Apps Contributor** on this one app, and nothing on the resource group.

![The container app has one secret, ai-endpoint](img/g4-secrets.png)

The list doesn't say where a value comes from. To see it, run
`az containerapp show -g rg-t207-fernmoor -n ca-claims-assistant --query properties.configuration.secrets`: it shows the vault's address and
the app's identity, never a value.

**As code:** `bicep/modules/app.bicep`.

<a id="g5"></a>
## G5 · Deploy, with an approval  (step 5)

1. Repo → **Settings** → **Secrets and variables** → **Actions**. Three identifiers, no client secret. This is Red's **move 1**.

![Repository secrets: client ID, subscription ID and tenant ID, and no client secret](img/g5-secrets.png)

2. **Actions** → **deploy** → **Run workflow** → `main`.
3. The run waits. Open it → **Review deployments** → tick `production` → **Approve and deploy**.

![The run is waiting for a review, with the Review deployments button](img/g5-waiting.png)

![After the approval: the reviewer and the wait timer are both recorded on the run](img/g5-approved.png)

4. Open **Sign in to Azure**. The log shows the subject that was sent. Then find `T207-DEPLOYED` in the next step.

![The log shows T207-DEPLOYED and T207-APP-USES-KEY-VAULT-REFERENCE](img/g5-log.png)


**As code:** `scripts/run-moves.ps1 -Only Deploy`. You still approve in the browser.

<a id="g6"></a>
## G6 · Moves 2, 3 and 4  (step 6)

| Move | Where | What you should see |
|---|---|---|
| 2 | same repo → **Actions** → **attack-no-environment** → Run | the login step shows `AADSTS700213`, and the subject ends in `ref:refs/heads/main` |
| 3 | same repo → **deploy** → Run workflow → branch **`quick-fix`** | the run fails before any step: the branch isn't allowed to deploy to `production` |
| 4 | repo `fernmoor-playground` → **attack-other-repo** → Run | the job runs with no approval, then `AADSTS700213` |

![Move 2: the subject ends in ref:refs/heads/main and Entra answers AADSTS700213](img/g6-no-environment.png)

![Move 3: branch quick-fix is not allowed to deploy to production](img/g6-branch-blocked.png)

![Move 4: the environment name matches, the repo does not, and Entra answers AADSTS700213](img/g6-other-repo.png)

After move 4, open **Settings → Environments** in the playground: `production` is there, with no rules. Nobody made it. The workflow did.

![The playground now has an environment named production that nobody configured](img/g6-ghost-environment.png)

Moves 2 and 4 show a green run, because the login step may fail so the next step can report it. Open the step to see the refusal.

<a id="g7"></a>
## G7 · Move 5: what masking misses  (step 7)

**Actions** → **leak-demo** → Run → approve. Open **Read the marker, then print it four ways**:
1. raw: `***`
2. Base64: `***` (the runner already knows that form)
3. a space between every letter: **readable**
4. the same text after `::add-mask::`: `***`

![The marker four ways: hidden raw, hidden as Base64, readable with spaces, hidden again once registered](img/g7-leak-demo.png)

The marker is harmless. If a real value ever shows up like line 3: **delete the log and rotate the value** (facts L3).

<a id="g8"></a>
## G8 · Break it  (step 8, preview)

Use `scripts/break-it.ps1` (see [break-it.md](../break-it.md)). While it's open, look at the identity → **Federated credentials**: two
entries now. Run `attack-other-repo` again and it signs in. Then run `-Phase Restore` and check that one entry is left.

![While it is open: two federated credentials, one of them break-it-org-wide](img/g8-wildcard-open.png)

![The untouched playground repo signs in and sees production](img/g8-got-in.png)

![After the restore: one credential again](img/g8-restored.png)

If the portal still shows two after the restore, reload the whole page. It keeps an old copy of the list.

---

## If something goes wrong

| You see | Why | Do |
|---|---|---|
| `AADSTS700213` on the real deploy, just after setup | the new credential hasn't spread yet | wait a few minutes, run again (facts E4) |
| `AADSTS700213` that doesn't go away | the subject differs | compare the subject in the login step's log with the credential, character by character |
| `AADSTS7002138` | only upper or lower case differs | copy the subject from the log |
| "Unable to get ACTIONS_ID_TOKEN_REQUEST_URL" | the job has no `id-token: write` | add it to that job's `permissions` |
| No **Review deployments** button | you're not a reviewer, or the timer is still running | check G1; wait for the timer |
| Reviewers aren't offered in Settings | a private repo on Free, Pro or Team | make the lab repo public (facts N7) |
