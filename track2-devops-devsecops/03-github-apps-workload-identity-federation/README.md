# T2·03 · Replacing Personal Access Tokens with GitHub Apps and Workload Identity Federation

**The video:** Track 2 · Block A · GH-100 (API access and integrations), AZ-401 (authentication and authorization).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/03-github-apps-workload-identity-federation/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-app-federation-no-key.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - GitHub part: runs in a **Free** org with private repos (a few Actions minutes from the free allowance).
> - **Workload federation for GitHub Apps is a public preview** (2026-12): the pages and limits can change.
> - Azure DevOps part (Step 8, optional): an Azure DevOps organization and an Azure subscription. The practice connection creates one empty resource group. Free.

> ⚠️ **Test organization only.** Step 2 changes an org-wide setting **by hand** (note the old value first). Step 7 uses a
> **throwaway classic token that you make and delete**. The scripts never create, print or store a token.

## The story

At Larkfield Bank (fictional), Ben's nightly job needed to read one repository. He gave it a classic token with `repo` scope.
Two years later a debug line printed it on line 4,812 of a build log. It could read every repository Ben could. The bank
found 1,100 more like it, 40 apps nobody approved, and Azure DevOps connections holding client secrets.

## Five piles, five replacements

| Pile | Before | After | Stops | The one setting |
|---|---|---|---|---|
| Same repo | classic PAT in a secret | **`GITHUB_TOKEN`** | a stored token for no reason | read by default (T2·06) |
| Robot, other repos | classic PAT in a secret | **GitHub App + workload federation** (preview) | one job opening every repo; a private key in a secret | one repo, file, branch, selected events |
| People's scripts | classic PAT, no end date | `gh` sign-in, or a **fine-grained PAT** | a token that follows the person everywhere | owner approval, short life |
| Connected apps | OAuth apps nobody approved | **owner approval**, then replace with GitHub Apps | access nobody remembers giving | app access restrictions |
| Azure DevOps → Azure | client secret | **workload identity federation** | a secret that leaks or expires | convert, one connection at a time |

Then the switch: **restrict classic tokens** in the org. [AI attack] An assistant that pastes a token into a commit has nothing to paste.

## Prerequisites

1. A **test GitHub organization** you own, and **GitHub CLI**:

   ```powershell
   gh auth login --scopes "repo,workflow,admin:org"
   ```
2. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>'; AppClientId = '<after guide G4>' }`.
3. Step 8 only: Azure CLI, signed in to the tenant of your Azure DevOps organization.

## Run it (in this order)

```powershell
node tests/policy-match.mjs                    # no sign-in: which runs would the policy trust?
./scripts/token-inventory.ps1                  # Step 1, read-only: names and counts
./scripts/deploy.ps1                           # Step 3: three private repos
# guide G4 and G5 in the browser: create the app, install it on ONE repo, add the policy; put AppClientId in config.local.psd1
./scripts/deploy.ps1                           # Step 5: APP_CLIENT_ID variable
./scripts/prove-app.ps1                        # Step 6: the trusted workflow, and the copy that gets a 401
./scripts/replay-leak.ps1                      # Step 7: asks for your throwaway classic token, then waits while you do guide G2, then tries again (G7)
./scripts/new-secret-connection.ps1 -Organization <url> -Project <name>          # Step 8, a connection to practise on
./scripts/convert-service-connections.ps1 -Organization <url> -Project <name>    # Step 8, lists only
./scripts/verify.ps1                           # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                         # asks before each delete, then lists what to remove by hand
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Inventory | `scripts/token-inventory.ps1` | [G1](guide/click-through.md#g1) |
| 2 | Restrict classic tokens; approve fine-grained | portal only | [G2](guide/click-through.md#g2) |
| 3 | Lab repos | `scripts/deploy.ps1` | — |
| 4 | Create the app, install it on one repo | portal only; checked against `app/expected-installation.json` | [G4](guide/click-through.md#g4) |
| 5 | Workload federation policy, client ID variable | portal; reviewed copy in `app/federation-policy.json` | [G5](guide/click-through.md#g5) |
| 6 | Prove it, and its untrusted copy | `scripts/prove-app.ps1` | [G6](guide/click-through.md#g6) |
| 7 | Break it: the leaked token, allowed and restricted | `scripts/replay-leak.ps1` | [break-it.md](break-it.md) |
| 8 | Azure DevOps: secrets to federation (optional) | `scripts/convert-service-connections.ps1`, `azure-pipelines/smoke-test.yml` | [G8](guide/click-through.md#g8) |

## Known limits (said honestly)

- **The org token policy has no setting in the REST API** that we could find (facts P7), so Step 2 is by hand and proven by trying.
- **`tests/policy-match.mjs` is a model** of the documented matching rule. GitHub's own 401 comes from `prove-app.ps1`.
- **A federation policy can't reduce permissions** (facts F5). The workflow narrows its own token with `permission-contents: read`;
  the app itself must be small.
- The inventory sees **names that look like tokens**. A token saved as `DEPLOY_THING` isn't counted.
- `convert-service-connections.ps1` only converts connections Azure DevOps made itself.
- Scanning for tokens that were already committed is T2·11's job.

## Tested

Offline on 2026-12-24: PowerShell, YAML and JSON parsed; actionlint clean; policy model 6 of 6
([evidence](evidence/README.md)). Steps 1 to 7 ran in a test GitHub org on 2026-12-24: all checks PASS.
Step 8 ran the same day in a test Azure DevOps project: converted, taken back to the secret, converted again, and the same pipeline
signed in first with `--password`, then with `--federated-token` ([both lines](evidence/live/pipeline-sign-in.txt)).
