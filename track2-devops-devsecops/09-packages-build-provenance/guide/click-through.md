# T2·09 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against Microsoft Learn and GitHub's docs
(facts.md).

> **Screenshots:** they come from the first live run, which hasn't happened yet. Labels will be checked against the live pages then.

---

<a id="g1"></a>
## G1 · The feed  (step 1)

**Where it lives:** Azure DevOps → your project → **Artifacts**.

1. **Create Feed** → name `orrin-packages` → tick **Include packages from common public sources** → **Create**.
2. **Feed settings** (gear) → **Upstream sources**. Delete every source except **npmjs**. One door, not five.
3. **Views**: `Local`, `Prerelease` and `Release` are already there.

The script makes an organization feed, so its address has no project name in it. A feed made in the portal belongs to a project and has one.

**As code:** `scripts/deploy.ps1`, step 1.

<a id="g2"></a>
## G2 · Let one version in  (step 2)

1. On your machine: `node scripts/judge-package.mjs semver 7.8.6`. Read the reasons, if there are any.
2. **Artifacts** → `orrin-packages` → **Search Upstream Sources** → **npmjs** → `semver`. Save version `7.8.6` to the feed.
3. Open the package → version `7.8.6` → **Promote** → view **Release** → **Promote**. You can't undo this.

**As code:** `scripts/approve-package.ps1`.

<a id="g3"></a>
## G3 · The build is a Reader  (step 3)

1. Azure DevOps → **Organization settings** → **Users** → **Add users** → search `id-t209-build` → access level **Basic** → **Add**.
2. **Artifacts** → **Feed settings** → **Permissions** → **Add users/groups** → `id-t209-build` → role **Feed Reader** ← **the one setting**.
3. Look at the other rows. In a normal feed the **Build Service** is **Feed and Upstream Reader (Collaborator)**. That role can bring new
   packages in.

**As code:** `bicep/identity.bicep`; `scripts/deploy.ps1`, step 3.

<a id="g4"></a>
## G4 · The trusted build  (step 4)

1. Repo `orrin-build-tools` → **Settings** → **General** → **Releases** → tick **Enable release immutability**. The same in `orrin-pump-console`.
2. Read `trusted-build.yml`. Three jobs: `build` can't sign, `attest` runs nothing from packages, `release` publishes.
3. `orrin-pump-console` → **Actions** → **release** → **Run workflow**. When it's green, open **Releases**: the newest one is marked **Immutable**.
4. Repo → **Actions** → **Attestations** (left menu) → open the newest one. It names the commit and the workflow.

**As code:** `trusted-build.yml`; `release.yml`.

<a id="g5"></a>
## G5 · Who built this?  (step 5)

1. **Actions** → **deploy** → **Run workflow** → paste the release's tag → run. The last line is `T209-DEPLOYED`.
2. The same question from your own machine:

```powershell
gh attestation verify pump-console.tgz --repo <org>/orrin-pump-console --signer-workflow <org>/orrin-build-tools/.github/workflows/trusted-build.yml
```

**As code:** `actions/verify-build/action.yml`.

<a id="g6"></a>
## G6 · One byte  (step 6)

**Actions** → **deploy** → **Run workflow** → the same tag, and tick **Lab: change one byte first**. The run fails with `T209-DEPLOY-REFUSED`.

<a id="g7"></a>
## G7 · The side door  (step 7)

**Actions** → **side-door** → **Run workflow**. Open the run and compare two steps: "Ask only did it come from our repo" passes, "did the
trusted build make it" fails.

<a id="g8"></a>
## G8 · The suggestion  (step 8)

**Actions** → **ai-suggestion** → **Run workflow**. The approved package answers. The suggested one gets a 404: `T209-PACKAGE-REFUSED`.
