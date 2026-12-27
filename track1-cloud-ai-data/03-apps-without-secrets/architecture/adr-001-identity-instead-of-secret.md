# ADR-001: The payroll sync app trusts a managed identity instead of holding a secret

**Status:** accepted · **Episode:** T1·03 · **Date:** 2026-12-25

## Context
Wrenfield's payroll sync reads payslips from Azure Storage and looks up staff in Microsoft Graph. It signs in with a client
secret pasted into a config file. Anyone who can read that file can be the app, from anywhere, for two years.

## Options
| | A. Keep the secret, store it in Key Vault | B. Managed identity only | C. App registration that trusts the managed identity (chosen) |
|---|---|---|---|
| Something to steal | yes, a secret still exists | no | no |
| Someone must rotate it | yes | no | no |
| Works for Azure resources | yes | yes | yes (the identity does that part) |
| Keeps the app's existing permissions and name | yes | no, they'd be granted again to the identity | yes |
| Reaches another tenant | yes | no | yes, if the app is multitenant |
| Cost | Key Vault operations | free | free |

## Decision
**C**, and **B for the storage half**. The managed identity reads storage directly, with one role on one container. For
Microsoft Graph, the existing app registration accepts the identity's token in place of a secret, so its permissions and
audit history stay where they are.

If you're starting from nothing, and everything lives in one tenant, choose **B**. It's one object fewer to look after.

## Consequences
- There's no secret to leak, find or rotate. An app management policy refuses new ones on this app.
- **Whoever can run code as the managed identity is the app.** Azure rights over the thing that uses the identity now
  matter as much as the secret did.
- A mistyped issuer, subject or audience saves without an error and fails at sign-in. So the lab proves the new sign-in
  first and deletes the old secret second.
- An app can hold 20 federated credentials at most. Each one is a trust, so review them like people.
- Conditional Access for workload identities can cover the app, but not the managed identity.
