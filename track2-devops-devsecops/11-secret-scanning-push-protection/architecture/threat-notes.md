# T2·11: threat notes

| Threat | Example at Marigold Pay | Control in this lab | Left for later |
|---|---|---|---|
| **Information disclosure:** a key in the history | added on Friday, deleted a minute later, public a year later | scan on the day it goes public; rotate | T2·14 does this for 1,400 repos |
| **Information disclosure:** a key in a new commit | typed into `refund.js` "for a second" | push protection | — |
| **Spoofing:** someone pays out with a copied key | a clone from before the fix | the old key answers 401 | no key at all: OIDC (T2·07) or a GitHub App (T2·03) |
| **Repudiation:** "it was only a test key" | the alert was born closed | `bypassed:true`, the audit log | delegated bypass |
| **Tampering:** switching the scanner off for one folder | `paths-ignore` in `.github/secret_scanning.yml` | not used here | CODEOWNERS on that file (T2·02) |
| **Evasion:** a key GitHub doesn't know | `mgld_live_…` | house-key check in every pull request | custom pattern, before the push |
| **Evasion:** a very large push | the scan runs out of time | alerts still come after the push | — |

## AI-specific
- [AI defender] A password like `tulip-monday-41` has no pattern. Only a model that reads the code around it can guess. That's
  AI-detected secrets (paid). It can miss, and it can be wrong, so a person closes the alert.
- [AI attack surface] An assistant copies the key from the example you gave it into the commit you accept. It must stop at a block and ask.
  It must never choose the reason.
