# T2·01 · Break it: SSO on, SCIM off

**The one change:** everything stays the same except the provisioning job.

```text
Entra > Enterprise apps > GitHub ... > Provisioning:   On  →  Off
```

Then disable one person in Entra and look at GitHub.

| After Tomas is disabled in Entra | Personal accounts, SAML only | Personal accounts + org SCIM | Managed users + SCIM |
|---|---|---|---|
| New browser sign-in | refused | refused | refused |
| Still an org member | **yes** | no | no, suspended |
| Token he authorized earlier | **still works** (facts S5) | no org access | account disabled |
| Private forks | stay | org access gone | deleted within 24 hours |

## See it on sample data (no enterprise needed)

```powershell
./tests/run-offline.ps1
```

Case A is column one: `dev-tomas:LEAVER-STILL-HAS-ACCESS` with two live credentials. Case D is the account nobody can
identify. These lists come from the docs, not from a live enterprise.

## See it live (needs a GHEC trial with SAML on an org of personal accounts)

1. Add a second test account to the org, sign it in through SSO, authorize a token for the org, and clone a repo.
2. Disable that person in Entra. Leave SCIM off.
3. Clone again with the same token: it works. `./scripts/leaver-audit.ps1` lists the account and exits 1.
4. Turn provisioning on, or remove the member by hand. Clone again: refused.

Use a throwaway account and token, and delete both afterwards.

## Restore

Turn provisioning back **On**, run `entra-provisioning-status.ps1` (all PASS), then `leaver-audit.ps1` (nobody found).
