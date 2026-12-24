# ADR-001: Managed users on GitHub.com, signed in with Entra OIDC

**Status:** accepted · **Episode:** T2·01 · **Date:** 2026-12-24

## Context
Larkfield Bank is creating its first GitHub enterprise for 600 developers. The type can't be converted later (facts T1).
The trigger was a leaver whose personal account stayed in an org for five months.

## Options
| | A. Personal accounts + SAML | B. Managed users, GitHub.com (chosen) | C. Managed users, data residency | D. Enterprise Server |
|---|---|---|---|---|
| Who owns the account | the person | the bank | the bank | the bank |
| Leaver, with SCIM | removed from the org | account suspended | account suspended | depends on your set-up |
| Leaver, without SCIM | **stays a member** | no accounts exist without provisioning | same as B | — |
| Public repos and outside contributions | yes | no: separate personal account | no | — |
| Where code is stored | USA by default | USA by default | a region you pick | your servers |
| Who patches it | GitHub | GitHub | GitHub | you |

## Decision
**B**, with **OIDC** and not SAML, because only OIDC gives GitHub the Conditional Access IP check on tokens and SSH keys
(facts S1, S3).

## Consequences
- Developers who work on open source keep a second, personal account. Tell them before day one.
- OIDC allows **one** managed enterprise per Entra tenant. A second enterprise has to use SAML.
- The setup user and its non-expiring SCIM token become the most sensitive credentials in the platform.
- If a regulator later asks for data residency, the move to C is a migration. Ask Legal **now**.
