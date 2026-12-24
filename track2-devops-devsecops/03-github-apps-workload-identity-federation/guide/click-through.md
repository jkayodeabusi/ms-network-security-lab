# T2·03 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against GitHub's docs and
Microsoft Learn on 2026-12-24 (facts.md), **not yet against the live pages**. App federation is a preview, so expect changes.

> **Screenshots: pending.** They're captured on the first live run, before teardown, with names and IDs hidden.

| Step | File to come | Shows |
|---|---|---|
| 02 | `img/t2-03-step-02-classic-restricted.png` | classic tokens restricted for the org |
| 04 | `img/t2-03-step-04-app-permissions.png` · `…-install.png` | Contents: read-only; only select repositories |
| 05 | `img/t2-03-step-05-policy.png` | the federation policy |
| 06 | `img/t2-03-step-06-trusted.png` · `…-copy-refused.png` | markers from both runs |
| 07 | `img/t2-03-step-07-leak.png` | 200/200, then 403/403 |
| 08 | `img/t2-03-step-08-convert.png` | Convert on a service connection |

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

In an enterprise, set it once: enterprise → **Policies** → **Personal access tokens**. If SCIM uses a classic token (T2·01),
exempt enterprise administrators from the lifetime rule (facts P6).

<a id="g4"></a>
## G4 · Create the app  (step 4, portal only)

**Click path:** org → **Settings** → **Developer settings** → **GitHub Apps** (or **Registered GitHub Apps**) → **New GitHub App**.
1. Name: `larkfield-release-bot` plus something unique (names are global). Put the slug in `AppSlug`.
2. Homepage URL: any page of yours. **Webhook → Active: off.**
3. **Repository permissions → Contents: Read-only.** Nothing else. Metadata: read is added for you.
4. **Only on this account** → **Create GitHub App**. **Don't generate a private key.**
5. Copy the **Client ID** into `scripts/config.local.psd1`.
6. **Install App** → your org → **Only select repositories** → `larkfield-ledger` → **Install**.

<a id="g5"></a>
## G5 · Trust one workflow  (step 5, preview, portal only)

**Click path:** the app → **Edit** → **Credentials** → **Workload federation** tab → **New policy**.
1. Issuer: GitHub Actions, default value → **Continue**.
2. Repository `larkfield-release-bot` · workflow file `.github/workflows/release-notes.yml` · branch `main`.
3. Trigger events: **Selected events** → `workflow_dispatch` → **Create policy**.

Keep `app/federation-policy.json` the same as the page: that's the copy people review. Then run `deploy.ps1` again.

For production, add the `environment` claim and a required reviewer on that environment, and protect `main` (T2·02).

<a id="g6"></a>
## G6 · See the difference  (step 6)

Repo `larkfield-release-bot` → **Actions** → run `release-notes`, then `untrusted-copy`, or run `prove-app.ps1`.
`401 Federated credential authentication failed` in the copy is the result you want.

<a id="g8"></a>
## G8 · Azure DevOps service connections  (step 8, optional)

**Click path:** project → **Project settings** → **Service connections** → pick one → **Convert** → **Convert** again to confirm.
1. **Convert** is offered only if Azure DevOps created the connection and one project uses it. For a shared one, stop sharing it first.
   For one made by hand, add a federated credential to its app registration yourself.
2. Run `azure-pipelines/smoke-test.yml` with your connection's name.
3. Under **Security**, don't grant access to all pipelines.
4. Going back: **seven days**. After that, delete the old secret from the app registration.

**As code:** `convert-service-connections.ps1` lists all of them; `-Convert <name>` changes one.
