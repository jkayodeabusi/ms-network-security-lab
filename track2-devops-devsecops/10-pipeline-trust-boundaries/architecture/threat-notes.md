# T2·10: threat notes

## Three bad days

| | What happens | What they reach | What stops the rest | What's still open |
|---|---|---|---|---|
| **1. A pull request attacks the poster site** | a stranger's code runs in a job | a clean machine and a read-only token, for a few minutes | line 1: no identity, no secrets, no trusted cache | the attacker can waste minutes; set a spending limit |
| **2. A bad package in the ticket app's build** | it changes the file before it's signed | **the ticket app, once that file is deployed.** The signature is valid | lines 2 and 3: no deploy identity, no other app, no gates | finding it: the approved list (T2·09), the gate and flag (T2·08), code and dependency scanning (T2·12, T2·13) |
| **3. Someone changes the trusted build** | every later release trusts the wrong thing | **everything it signs** | few members, two approvals, immutable releases (T2·09) | this risk is moved into one repo, not removed |

## STRIDE

| Threat | Example at Northgate | Line |
|---|---|---|
| Spoofing | an image that only looks like ours | 5 |
| Tampering | a job reads what the last one left on the machine | 4 |
| Tampering | a poisoned cache | 1 |
| Repudiation | "I deployed it by hand, it was urgent" | 5 |
| Information disclosure | a build that lists every service connection | 3 |
| Denial of service | approvals nobody has time to read | 3 |
| Elevation of privilege | the poster site opens the gates | 2 and 3 |

## AI-specific
- [AI workload] A coding agent is a fast contributor whose work nobody has reviewed yet. It belongs before line 1. It never approves, never
  merges, and never holds a deploy identity.
