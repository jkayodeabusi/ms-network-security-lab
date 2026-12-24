# T2·03 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against GitHub's docs and
Microsoft Learn on 2026-12-24 (facts.md). G4 to G6 were then done on the live pages the same day. App federation is a
preview, so expect changes.

> **Screenshots:** from the live run on 2026-12-24, with the org name hidden. Step 07 is the script's real output,
> redrawn as an image. Step 08 (Azure DevOps) is still to come.

---

<a id="g1"></a>
## G1 · What's out there  (step 1)

Org → **Settings** → **GitHub Apps** (installed apps) · **OAuth app policy** · **Personal access tokens** → **Active tokens**
(fine-grained only). **As code:** `token-inventory.ps1`.

<a id="g2"></a>
## G2 · Token policy  (step 2, portal only)

**Click path:** org → **Settings** → **Personal access tokens** → **Settings**. **Write down the current values first.**
1. **Fine-grained tokens** tab: keep them allowed, set a maximum lifetime, and **require administrator approval**.
2. **Tokens (classic)** tab: **Restrict access via personal access tokens (classic)** → **Save**. Do this last, after Step 7's first phase.

![Classic tokens restricted for the organization](img/t2-03-step-02-classic-restricted.png)

In an enterprise, set it once: enterprise → **Policies** → **Personal access tokens**. If SCIM uses a classic token (T2·01),
exempt enterprise administrators from the lifetime rule (facts P6).

<a id="g4"></a>
## G4 · Create the app  (step 4, portal only)

**Click path:** org → **Settings** → **Developer settings** → **GitHub Apps** (or **Registered GitHub Apps**) → **New GitHub App**.
1. Name: `larkfield-release-bot` plus something unique (names are global). Put the slug in `AppSlug`.
2. Homepage URL: any page of yours. **Webhook → Active: off.**
3. **Repository permissions → Contents: Read-only.** Nothing else. Metadata: read is added for you.
4. **Only on this account** → **Create GitHub App**. **Don't generate a private key.**
   The green banner says you must generate a private key to install the app. You don't: with a federation policy, the app
   installs and works with **0 key pairs**. Do G5 first, then item 6 here.
5. Copy the **Client ID** into `scripts/config.local.psd1`.
6. **Install App** → your org → **Only select repositories** → `larkfield-ledger` → **Install**.

![Contents is read-only, everything else has no access](img/t2-03-step-04-app-permissions.png)
![Installed on one selected repository, read access only](img/t2-03-step-04-install.png)

<a id="g5"></a>
## G5 · Trust one workflow  (step 5, preview, portal only)

**Click path:** the app → **Credentials** → **Workload federation** tab → **New policy**.
1. Name: `release-notes-main`. Issuer: GitHub Actions, default value → **Continue**.
2. Repository `larkfield-release-bot` · workflow file `.github/workflows/release-notes.yml` · branch `main`.
3. Trigger events: **Selected events** → `workflow_dispatch` → **Create policy**.

![The policy: one repository, one workflow file, one branch, one event](img/t2-03-step-05-policy.png)

Keep `app/federation-policy.json` the same as the page: that's the copy people review. Then run `deploy.ps1` again.

For production, add the `environment` claim and a required reviewer on that environment, and protect `main` (T2·02).

<a id="g6"></a>
## G6 · See the difference  (step 6)

Repo `larkfield-release-bot` → **Actions** → run `release-notes`, then `untrusted-copy`, or run `prove-app.ps1`.
`401 Federated credential authentication failed` in the copy is the result you want. The copy's run still shows green, because its token
step is allowed to fail so the next step can report it. Open the step to see the refusal.

![Trusted run: one repo reachable, notes repo 404, write 403](img/t2-03-step-06-trusted.png)
![The copy: no private key, OIDC tried, HTTP 401](img/t2-03-step-06-copy-refused.png)

<a id="g7"></a>
## G7 · Replay a leaked classic token  (step 7)

1. Your avatar → **Settings** → **Developer settings** → **Personal access tokens** → **Tokens (classic)** →
   **Generate new token (classic)**. Note: `t203-throwaway`. Expiration: **7 days**. Scope: **repo** only → **Generate token**.
2. Check that the org still **allows** classic tokens (the G2 page). Then run `replay-leak.ps1` in your own terminal and
   paste the token when asked. It isn't shown or saved. Both private repos answer **200**.
3. The script waits. Do G2, item 2 (restrict classic tokens, **Save**), then press Enter. Both answer **403**.
4. Delete the token on the page from item 1.

![Allowed: 200 and 200. Restricted: 403 and 403, with GitHub's reason](img/t2-03-step-07-leak.png)

**If something goes wrong**
- *"That is not a CLASSIC token"*: you're on the fine-grained page. The classic page has a **Note** box and a **Select scopes** list.
- *Still 200 after restricting*: the choice wasn't saved. Click **Save**, reload the page, check that Restrict is still selected.

<a id="g8"></a>
## G8 · Azure DevOps service connections  (step 8, optional)

**Click path:** project → **Project settings** → **Service connections** → pick one → **Convert** → **Convert** again to confirm.
1. **Convert** is offered only if Azure DevOps created the connection and one project uses it. For a shared one, stop sharing it first.
   For one made by hand, add a federated credential to its app registration yourself.
2. Run `azure-pipelines/smoke-test.yml` with your connection's name.
3. Under **Security**, don't grant access to all pipelines.
4. Going back: **seven days**. After that, delete the old secret from the app registration.

5. **Look at the role.** Manage service connection roles. In our run Azure DevOps gave the connection **Contributor**, although we had
   called it `larkfield-prod-reader`. A name isn't a permission: lower it to what the pipeline needs.

![Before: Azure DevOps offers Convert](img/g8-connection-secret.png)
![After: federated, with a way back](img/g8-connection-federated.png)
![The list shows how each connection signs in](img/g8-connections.png)
![The smoke test in Azure Repos](img/g8-code.png)
![Three runs, all green](img/g8-pipeline-runs.png)
![Run 1 signs in with a password](img/g8-run-secret.png)
![Run 3, after the conversion](img/g8-run-federated.png)
![The two sign-in lines side by side](img/iac-login.png)

**As code:** `new-secret-connection.ps1` makes one to practise on. `convert-service-connections.ps1` lists all of them; `-Convert <name>`
changes one, and `-Back` returns it to its secret.

![List, convert, list again](img/iac-convert.png)

**Wait for it.** Our first conversion was accepted at once, but the next run, seconds later, **still used the password**. The script now
reads the connection back before it says OK. Green doesn't mean converted: look at the sign-in line in the log.
