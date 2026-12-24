# fernmoor-claims-assistant

Lab repo for T2·07 (Fernmoor Insurance is fictional). It deploys one Azure container app with OIDC and no stored credential.

| Workflow | What it shows |
|---|---|
| `deploy.yml` | the real deploy: `environment: production`, approval, OIDC sign-in |
| `attack-no-environment.yml` | same repo, same IDs, no environment: Entra refuses |
| `leak-demo.yml` | masking, and what it misses, with a harmless marker |

There is no `pull_request` trigger, so nobody outside can start these runs.
