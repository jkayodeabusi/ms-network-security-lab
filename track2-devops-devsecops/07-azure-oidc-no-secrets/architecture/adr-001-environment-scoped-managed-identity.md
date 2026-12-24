# ADR-001: One managed identity per app and environment, trusted by exact subject

**Status:** accepted · **Episode:** T2·07 · **Date:** 2026-12-24

## Context
Thirty pipelines sign in to Azure with client secrets. We want no stored credential, and a deploy only from reviewed code.

## Options
| | A. Client secret | B. App registration + OIDC | C. Managed identity + OIDC, exact subject (chosen) | D. One identity + org-wide wildcard |
|---|---|---|---|---|
| Stored credential | yes | none | none | none |
| Someone can add a password later | yes | **yes** | **no**, managed identities have none | depends on the identity type |
| Who can deploy | whoever holds it | the repo and environment named | the repo and environment named | **every repo in the org** |
| Lives in | Entra | Entra | the resource group, as Bicep | either |
| Upkeep | rotate | one credential per repo and environment | same, 20 per identity | none, which is why people pick it |
| Status | GA | GA | GA | preview |

## Decision
**C.** The subject is scoped to an **environment**, not a branch, so GitHub's reviewers, timer and branch rule sit in front of it.
Use **B** when the same identity must work in another tenant or call APIs that need an app registration.

## Consequences
- The environment rules are now part of the security of Azure. Losing the branch rule opens production.
- Adding or removing `environment:` in a workflow changes the subject and breaks the login. That's a feature.
- Renaming or transferring an older repo changes its subject to the ID format (facts O4). Update the credential in the same change.
- We ask GitHub for the subject and pass it to Bicep. Azure accepts a wrong one without a warning (facts E3).
