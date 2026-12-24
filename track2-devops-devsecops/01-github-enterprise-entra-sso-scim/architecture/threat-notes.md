# T2·01: threat notes

| Threat | Example at Larkfield | Control in this lab | Left for later |
|---|---|---|---|
| **Elevation:** access outlives the job | Tomas is a member five months after leaving | managed users + SCIM; `leaver-audit.ps1` weekly | — |
| **Spoofing:** stolen token or SSH key | a laptop token used from another network | OIDC with Conditional Access IP conditions | fewer tokens at all (T2·03) |
| **Spoofing:** stolen browser session | a hijacked session creates a new token | proof of presence (preview) | phishing-resistant sign-in (T1·01) |
| **Information disclosure:** a private corner | internal code forked to a personal account | forking off; no repos in user accounts | secret scanning (T2·11) |
| **Repudiation:** nobody can say who did it | a repo made public, no record | audit stream to Event Hubs, send-only key | detections in Sentinel (T1·25) |
| **Denial of service:** Entra outage | nobody can sign in to fix production | setup user + recovery codes, tested | — |
| **Silent failure:** SCIM stops | the token is revoked, the job quarantines | provisioning status check; notification email | — |

## AI-specific
- Delegated Copilot policies usually resolve to the **least restrictive** org (facts C2). Enforce sensitive ones at the enterprise.
- Content exclusion is a filter with uneven tool support (facts C5). It isn't access control. Keep secrets out of repos.
- The MCP policy covers Copilot only; other AI hosts need their own control (facts C4).
