# T2·09 · Securing Packages and Build Provenance with Azure Artifacts and GitHub Attestations

**The video:** Track 2 · Block B · GH-200 (actions, attestations), AZ-401 (package management).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/09-packages-build-provenance/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-reader-view-trusted-build.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - Free: Azure Artifacts up to 2 GiB, one managed identity, public GitHub repos on a Free org.
> - The build identity uses one **Basic** seat in Azure DevOps. The first five are free.
> - Attestations on **private** repos need GitHub Enterprise Cloud. GitHub's package firewall does too (preview, not in this lab).

> ⚠️ **This lab writes to a public record.** Signed statements from public repos go into Sigstore's public transparency log with your org
> and repo name, and can't be removed. `.npmrc` in the public repo also shows your Azure DevOps org name. Use test orgs whose names you
> don't mind showing.

## The story

Orrin Medical (fictional) writes software for infusion pumps. The regulator arrives in ten working days with four questions about the latest
release. The build log says "success" and answers none of them. The day before, an AI assistant suggests a package nobody approved.

## Four questions, four pieces

| Question | The piece | The one setting |
|---|---|---|
| What's in it? | **Azure Artifacts feed** and the lockfile | one upstream; `npm ci` |
| Who let it in? | **`@Release` view**, and a build that is only **Feed Reader** | the registry address ends in `@Release` |
| Who built it? | **Trusted build** and its **attestation** | check `--signer-workflow`, not only `--repo` |
| Is it the same file? | **Immutable release** | draft, attach, then publish |

**What surprises people:** an upstream source doesn't stop a made-up package name. Once an attacker registers it, it exists, and the feed
fetches it. What stops it is that the build may not fetch anything new.

## Prerequisites

1. A **test GitHub organization** you own, and **GitHub CLI**: `gh auth login --scopes "repo,workflow"`
2. A **test Azure DevOps organization** connected to your Microsoft Entra tenant, where you're Project Collection Administrator.
3. **Azure CLI**, signed in to the same tenant, on a **test subscription** where you're Owner.
4. **Node.js 24** and git.
5. `scripts/config.local.psd1` (git-ignored): `@{ Org = '...'; AdoOrg = '...'; SubscriptionId = '...' }`

## Run it (in this order)

```powershell
node --test tests/packages.test.mjs         # no sign-in: real npm against two small registries on your machine
node scripts/judge-package.mjs semver 7.8.6 # no sign-in: the questions before a package gets in
./scripts/deploy.ps1 -WhatIf                # changes nothing
./scripts/deploy.ps1                        # Steps 1 to 4
./scripts/run-moves.ps1                     # Steps 4 to 8, about 3 minutes
./scripts/break-it.ps1 -Phase Open          # Step 9: one line in .npmrc. Asks first
./scripts/break-it.ps1 -Phase Restore       # do this right after
./scripts/verify.ps1                        # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                      # removes the build identity. The feed and the repos are free and stay
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | The feed, one upstream, the view | `scripts/deploy.ps1` | [G1](guide/click-through.md#g1) |
| 2 | Approve one exact version | `scripts/approve-package.ps1`, `scripts/judge-package.mjs` | [G2](guide/click-through.md#g2) |
| 3 | The build is only a Reader | `bicep/identity.bicep`, `scripts/deploy.ps1` | [G3](guide/click-through.md#g3) |
| 4 | The trusted build and an immutable release | `repos/orrin-build-tools/.github/workflows/trusted-build.yml` | [G4](guide/click-through.md#g4) |
| 5 | Verify, then deploy | `repos/orrin-build-tools/actions/verify-build/action.yml` | [G5](guide/click-through.md#g5) |
| 6 | One byte changed: refused | `repos/orrin-pump-console/.github/workflows/deploy.yml` | [G6](guide/click-through.md#g6) |
| 7 | The side door: refused | `…/side-door.yml` | [G7](guide/click-through.md#g7) |
| 8 | The AI's suggestion: refused | `…/ai-suggestion.yml` | [G8](guide/click-through.md#g8) |
| 9 | Break it: one line in `.npmrc` | `scripts/break-it.ps1` | [break-it.md](break-it.md) |

## Known limits (said honestly)

- **The "attacker's" package is `left-pad`:** real, harmless, not approved. Never test with a real squatted package.
- **The deploy target is a stand-in.** It prints a line. T2·08 has the real release path.
- **`.npmrc` is protected by review, not by force.** CODEOWNERS only counts with a ruleset that requires it (T2·02). Blocking other
  registries on the network is the stronger control.
- **A signature isn't a safety check.** It says who built the file.
- `ai-suggestion.yml` and `side-door.yml` exist to be refused. Don't copy them.

## Tested

Offline on 2026-12-24: Bicep compiles, PowerShell, YAML and JSON parsed, actionlint clean, npm and product tests 9 of 9
([evidence](evidence/README.md)). 

**Run live on 2026-12-24** in test organizations ([evidence](evidence/live/)): every step PASS in `verify.ps1`. The live run changed the lab:

- `.npmrc` got a second line for our own `@orrin` packages. Without it, the break-it failed for the wrong reason ([why](break-it.md)).
- `ai-suggestion.yml` signs in before its first question, says **which** package was refused, and also asks the feed without the view.
- The scripts wait for a new feed, can run twice, and no longer cut addresses at `&` on Windows.
