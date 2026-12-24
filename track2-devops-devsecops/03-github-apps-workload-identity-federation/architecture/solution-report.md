# T2·03 · Replacing Personal Access Tokens with GitHub Apps and Workload Identity Federation

**Solution report** · status: **built and checked offline 2026-12-24** · **run live the same day, Azure DevOps included** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Larkfield Bank (fictional) |
| **The problem** | a classic token made for one repo was printed in a build log and could read every repo its owner could; 1,100 more like it |
| **What must stay true** | no standing secret for a robot; each identity reaches only what its job needs; whatever leaks is small and short-lived |
| **Track and tags** | Track 2 · Block A · GH-100, AZ-401 |

## 1. Five piles
1. **Same repo:** `GITHUB_TOKEN`, read by default.
2. **Robot across repos:** a GitHub App on one repo, trusted through workload federation (public preview), no private key.
3. **People:** `gh` sign-in, or a fine-grained token with approval and an end date.
4. **Connected apps:** owner approval, then replace.
5. **Azure DevOps:** service connections converted to workload identity federation.

Then restrict classic tokens, one organization at a time.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · Look | `token-inventory.ps1` | names and counts |
| 2 · The robot | app, installation, federation policy | an identity with no key |
| 3 · Prove | `prove-app.ps1` | 1 repo, read only; the copy gets a 401 |
| 4 · People and apps | fine-grained approval, app restrictions | an owner decides |
| 5 · Azure DevOps | `convert-service-connections.ps1` | no secrets in connections |
| 6 · Restrict and replay | classic tokens off; `replay-leak.ps1` | 200 becomes 403 |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | PowerShell, YAML, JSON parsed; actionlint | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | federation policy model, six runs | 6 of 6: only the release workflow on main is trusted (`evidence/policy-match.txt`) |
| C | trusted run: 1 repo, ledger read, notes refused, write refused | PASS (2026-12-24; `evidence/prove-app.json`) |
| D | untrusted copy: no token | HTTP 401 (2026-12-24; `evidence/prove-app.json`) |
| E | leaked classic token, allowed then restricted | 200/200, then 403/403 (2026-12-24; `evidence/leak-*.json`) |
| F | service connection converted and smoke-tested | password before, federated token after; the way back works too (`evidence/live/`) |

## 4. Decisions and limits
- [ADR-001](adr-001-app-federation-no-key.md): an app with federation, no private key.
- App federation is a public preview. The GA fallback is a private key in Key Vault.
- The org token policy is set by hand and proven by trying; no REST setting was found.
- The policy model follows the documented rule; it isn't GitHub's code.
