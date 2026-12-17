# T2·05: threat notes

| Threat | Example at Brightwell | Control in this lab | Left for later |
|---|---|---|---|
| **Tampering:** moving pointer | `ubuntu-latest` changes image under you | pinned `runner-label`; image printed in the summary | — |
| **Tampering:** shared pipeline changed | a push to platform `main` reaches every `@main` caller | callers pin `@v1`; tag cut by the platform team | SHA pinning and lockfiles (T2·06), rulesets (T2·02) |
| **Elevation of privilege:** broad token | a pasted copy uses `permissions: write-all` | reusable workflow asks `contents: read`; callers can't raise it | org default token read-only (T2·06) |
| **Information disclosure:** secrets | `secrets: inherit` passes every secret | only one secret declared; prefer explicit secrets for sensitive repos | OIDC instead of stored secrets (T2·07) |
| **Repudiation** | "which build shipped this?" | artifact named `<service>-<sha7>`; job summary | build provenance / attestations (T2·09) |

## AI-specific
- A Copilot draft is a proposal. Review it for `write-all`, unpinned actions and pasted pipelines before merge (`ai-review/README.md`).
