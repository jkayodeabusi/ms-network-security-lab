# T1·03: threat notes

A short STRIDE pass on apps that sign in, plus the AI-specific points.

| Threat | Example at Wrenfield | Control in this lab | Left for later |
|---|---|---|---|
| **Spoofing:** a fake helper app | "AI Mail Assistant" looks like a product people already use | user consent limited to basic sign-in; admin consent workflow | Safe Links and phishing protection (T1·19) |
| **Spoofing:** a stolen secret | the payroll sync secret is copied from a config file | no secret: managed identity plus federated credential | source control scanning (T2·11) |
| **Tampering:** consent opened again | someone sets user consent back to "allow for all apps" | `verify.ps1` fails on a rule that isn't read from the config | alert on the setting change (Sentinel, T1·27) |
| **Repudiation** | "I never approved that app" | audit log for consent; the review and revoke scripts save who said yes | — |
| **Information disclosure:** mail read in bulk | the app reads payroll mail with a refresh token | revoke script: disable, remove consent, revoke sessions | app governance detections (Step 9, portal) |
| **Information disclosure:** storage keys | an account key opens every container | shared key access off; one role on one container | private endpoints (network block) |
| **Denial of service:** a real app cut off | an automatic policy disables a working integration | app governance starts with alerts only; the new sign-in is proved before the secret goes | — |
| **Elevation of privilege:** app permissions | an app holds more than it uses | one permission, checked by `verify.ps1`; the proof shows it can't read groups | least-privilege review each quarter |

## AI-specific
- **[AI attack] The lure is the AI brand.** People expect an AI assistant to ask for their mail, so the request looks normal.
  Security researchers have also shown a Copilot Studio agent used as the wrapper for a consent phish.
- **A verified publisher badge isn't proof of good intent.** Attackers have had badges too. The permission limit does the work.
- **Real AI assistants need the same review.** A genuine app with `Mail.Read` and `offline_access` still reads mail when the
  user is away. Approve it on purpose, for a named group, or not at all.
- **AI agents are workload identities as well.** They get their own episode: T1·04, Microsoft Entra Agent ID.
