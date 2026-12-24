# T2·07: threat notes

| Threat | Example at Fernmoor | Control in this lab | Left for later |
|---|---|---|---|
| **Information disclosure:** a credential in a log | a spaced-out client secret in a fork's pull request run | no credential exists | push protection (T2·11) |
| **Spoofing:** another workflow uses the identity | a new workflow with no environment | the subject must name the environment | — |
| **Elevation:** unreviewed code deploys | the real workflow edited on a branch | deployment branches: `main` only; reviewer | rulesets on `main` (T2·02) |
| **Spoofing:** another repo names the same environment | the playground repo | the subject names one repo, by ID | — |
| **Spoofing:** a stranger takes over an old org or repo name | a renamed company | IDs in the subject (facts O4) | — |
| **Elevation:** admins walk around the gate | "just this once" on a Friday | untick admin bypass (guide G1) | alert on bypasses (T2·15) |
| **Information disclosure:** the pipeline prints a fetched value | a debug step | the app reads its own vault; mask every form of anything the pipeline does fetch | — |
| **Elevation:** a deployer reads the app's secrets through the app | new code that prints its own settings | review and approval; one identity per app | code scanning (T2·12) |
| **Tampering:** a compromised action in the deploy job uses the token | a hijacked tag | actions pinned to a commit; `id-token: write` on the deploy job only | hardened workflows (T2·06) |

## AI-specific
- [AI workload] The assistant's endpoint isn't a password, but whoever changes it decides which model reads customers' claims.
  Treat it as production config: in the vault, changed through review.
- The app itself should reach its model with its managed identity, not a key (T1·15).
