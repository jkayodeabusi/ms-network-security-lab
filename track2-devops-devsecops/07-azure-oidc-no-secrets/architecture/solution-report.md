# T2·07 · Deploying to Azure from GitHub Actions Without Secrets Using OIDC

**Solution report** · status: **run live 2026-12-24, all checks PASS, Azure torn down** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Fernmoor Insurance (fictional) |
| **The problem** | a production client secret was printed in the log of a fork's pull request; thirty more like it |
| **What must stay true** | no stored credential for Azure; only reviewed code on `main` deploys; the pipeline can't print what it never reads |
| **Track and tags** | Track 2 · Block B · GH-200, AZ-401 |

## 1. The design
1. **A deploy identity with no password**, with one role on one app and one on the pipeline's vault.
2. **One federated credential**: this repo, by ID, in the `production` environment. Exact match.
3. **The environment is the gate**: `main` only, a reviewer, a wait timer, no admin bypass.
4. **The app reads its own config** from its own vault, with its own identity. The pipeline deploys a pointer.

Two locks, and both must say yes: GitHub decides **which code** may use the environment, and Entra decides **which repo and
environment** may use the identity.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · The gate | two repos, the `production` environment | rules GitHub enforces before a job starts |
| 2 · The trust | managed identity, federated credential, two vaults | no password anywhere |
| 3 · The deploy | the app, `deploy.yml` | a release with an approval |
| 4 · The moves | `run-moves.ps1` | four attacks, each refused for the right reason |
| 5 · Break it | `break-it.ps1` | one wildcard opens production, and removing it closes it |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | Bicep, PowerShell, YAML, JSON; actionlint | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | trust model, ten runs | 10 of 10 as documented (`evidence/trust-model.txt`) |
| C | a real deploy with no stored credential | PASS (`evidence/moves.txt`) |
| D | moves 2, 3 and 4 refused | PASS: GitHub blocked the branch, Entra answered AADSTS700213 twice (`evidence/run-logs.txt`) |
| E | the marker printed four ways | raw and Base64 hidden, spaced-out readable until registered (`evidence/run-logs.txt`) |
| F | the org-wide wildcard, open and restored | the other repo got in, then was refused again (`evidence/break-it.txt`) |

## 4. Decisions and limits
- [ADR-001](adr-001-environment-scoped-managed-identity.md): one managed identity per app and environment, exact subject.
- The deployer can still reach the app's secrets through the app (facts K7). Approval is the control.
- On GitHub Free, Pro and Team, reviewers and timers need a public repo.
- The trust model follows the documented rules; it isn't GitHub's or Entra's code.
