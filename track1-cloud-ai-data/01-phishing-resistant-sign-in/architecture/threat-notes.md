# T1·01: threat notes

A short STRIDE pass on the sign-in path, plus the AI-specific risks this design does and does not address.

| Threat | Example at Harbourline | Control in this lab | Left for later |
|---|---|---|---|
| **Spoofing:** push bombing | 40 prompts at 02:07 until one is approved | passkeys; Phishing-resistant MFA strength in CA | — |
| **Spoofing:** adversary-in-the-middle page | a look-alike sign-in page relays the session | the passkey is bound to the real site; the fake page gets nothing | Defender for Office 365 Safe Links (later Track 1 episode) |
| **Spoofing:** the help desk | an AI-cloned voice asks for a reset | Verified ID Face Check before a TAP; SMS and voice removed | a written help-desk runbook |
| **Spoofing:** stolen session token | a cookie stolen by malware is replayed from another network | CAE strict location blocks use outside the office named location (built Off) | token protection (sign-in session binding) |
| **Tampering:** policies changed quietly | someone switches a CA policy off | `verify.ps1` reads every setting back | protected actions on CA (T1·02) |
| **Repudiation** | "I never approved that sign-in" | sign-in logs with the report-only result per policy | logs to Log Analytics / Sentinel (later episodes) |
| **Information disclosure** | the lab's real IPs or tenant IDs end up on GitHub | values live only in the git-ignored `config.local.psd1` | — |
| **Denial of service:** locked out | a bad policy blocks every admin | two break-glass accounts excluded everywhere; report-only first | break-glass sign-in alert (T1·02) |
| **Elevation of privilege** | a phished admin account | admins are in the Phishing-resistant MFA policy too | PIM and expiring admin rights (T1·02) |

## AI-specific
- **Voice cloning** beats any check based on how someone sounds. Face Check compares a live face with the photo in the Verified Employee credential, and it is billed per check.
- **ID Protection** is machine learning on sign-in signals. Its scores feed CA here; a false positive only means a step-up to a passkey.
- **Deepfaked video** against Face Check is a known risk. Microsoft's liveness check is the control, and it isn't something this lab can test.
