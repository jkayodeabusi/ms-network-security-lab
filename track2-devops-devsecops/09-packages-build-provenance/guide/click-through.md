# T2·09 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against Microsoft Learn and GitHub's docs
(facts.md).

> **Screenshots:** from the live run on 2026-12-24, with names and IDs hidden. The dark pictures are the scripts' real output.

---

## The whole build as code

![What the script would do, before it does it](img/iac-whatif.png)
![The live run](img/iac-deploy.png)
![Bicep afterwards: nothing left to change](img/iac-bicep.png)

A brand-new feed isn't ready at once. For about a minute parts of Azure DevOps still said "doesn't exist", so the script waits.

<a id="g1"></a>
## G1 · The feed  (step 1)

**Where it lives:** Azure DevOps → your project → **Artifacts**.

1. **Create Feed** → name `orrin-packages` → tick **Include packages from common public sources** → **Create**.
2. **Feed settings** (gear) → **Upstream sources**. Delete every source except **npmjs**. One door, not five.
3. **Views**: `Local`, `Prerelease` and `Release` are already there.

The script makes an organization feed, so its address has no project name in it. A feed made in the portal belongs to a project and has one.

**As code:** `scripts/deploy.ps1`, step 1.

![The feed: two packages, and where each came from](img/g1-feed.png)
![One upstream source](img/g1-upstream.png)
![The three views](img/g1-views.png)

<a id="g2"></a>
## G2 · Let one version in  (step 2)

1. On your machine: `node scripts/judge-package.mjs semver 7.8.6`. Read the reasons, if there are any.
2. **Artifacts** → `orrin-packages` → **Search Upstream Sources** → **npmjs** → `semver`. Save version `7.8.6` to the feed.
3. Open the package → version `7.8.6` → **Promote** → view **Release** → **Promote**. You can't undo this.

**As code:** `scripts/approve-package.ps1`.

![The Release view: the approved list](img/g2-view.png)
![The Promote button. There is no way back](img/g2-package.png)

<a id="g3"></a>
## G3 · The build is a Reader  (step 3)

1. Azure DevOps → **Organization settings** → **Users** → **Add users** → search `id-t209-build` → access level **Basic** → **Add**.
2. **Artifacts** → **Feed settings** → **Permissions** → **Add users/groups** → `id-t209-build` → role **Feed Reader** ← **the one setting**.
3. Look at the other rows. In a normal feed the **Build Service** is **Feed and Upstream Reader (Collaborator)**. That role can bring new
   packages in.

**As code:** `bicep/identity.bicep`; `scripts/deploy.ps1`, step 3.

![The build identity in Azure DevOps](img/g3-users.png)
![Feed Reader, and nothing more](img/g3-permissions.png)
![In Azure: one identity](img/g3-rg.png)
![Deployed by Bicep](img/g3-deployments.png)
![It trusts one repo, on main](img/g3-federated.png)
![No Azure role at all](img/g3-roles.png)

<a id="g4"></a>
## G4 · The trusted build  (step 4)

1. Repo `orrin-build-tools` → **Settings** → **General** → **Releases** → tick **Enable release immutability**. The same in `orrin-pump-console`.
2. Read `trusted-build.yml`. Three jobs: `build` can't sign, `attest` runs nothing from packages, `release` publishes.
3. `orrin-pump-console` → **Actions** → **release** → **Run workflow**. When it's green, open **Releases**: the newest one is marked **Immutable**.
4. Repo → **Actions** → **Attestations** (left menu) → open the newest one. It names the commit and the workflow.

**As code:** `trusted-build.yml`; `release.yml`.

![Enable release immutability](img/g4-immutable.png)
![Three jobs: build, attest, release](img/g4-run.png)
![The release is marked Immutable](img/g4-release.png)
![Both signatures look fine in the list](img/g4-attestations.png)
![The trusted one: the signer is trusted-build](img/g4-attestation-trusted.png)

Look at **Build Signer URI**. It names the workflow that signed. That line is what `--signer-workflow` checks.

<a id="g5"></a>
## G5 · Who built this?  (step 5)

1. **Actions** → **deploy** → **Run workflow** → paste the release's tag → run. The last line is `T209-DEPLOYED`.
2. The same question from your own machine:

```powershell
gh attestation verify pump-console.tgz --repo <org>/orrin-pump-console --signer-workflow <org>/orrin-build-tools/.github/workflows/trusted-build.yml
```

**As code:** `actions/verify-build/action.yml`.

![Proven, then deployed](img/g5-run.png)

<a id="g6"></a>
## G6 · One byte  (step 6)

**Actions** → **deploy** → **Run workflow** → the same tag, and tick **Lab: change one byte first**. The run fails with `T209-DEPLOY-REFUSED`.

![One byte changed: no statement exists for this file](img/g6-run.png)

<a id="g7"></a>
## G7 · The side door  (step 7)

**Actions** → **side-door** → **Run workflow**. Open the run and compare two steps: "Ask only did it come from our repo" passes, "did the
trusted build make it" fails.

![Same repo: passes. Trusted build: refused](img/g7-run.png)
![Its statement: the signer is side-door, not trusted-build](img/g4-attestation.png)

<a id="g8"></a>
## G8 · The suggestion  (step 8)

**Actions** → **ai-suggestion** → **Run workflow**. The approved package answers. The suggested one gets a 404: `T209-PACKAGE-REFUSED`.

![The suggestion, the line changed, and the role alone](img/iac-suggestion.png)
![Everything read back](img/iac-verify.png)
