# T2·04: threat notes, and three bad days

| Threat | Example at Larkfield | Control in this design | Where it's built |
|---|---|---|---|
| **Elevation:** a stolen owner session | one of nine owners is phished | no standing owners; a second person approves | T1·02, ADR-004 |
| **Tampering:** a rule switched off for five minutes | off, push, on again | pull request for rules; nightly comparison; audit stream | T2·02, ADR-003 |
| **Repudiation:** "it wasn't me" | nobody knows who changed it | pull request history; logs out of the owners' reach | T2·01, ADR-005 |
| **Lateral movement:** from an old pipeline to payments | an Azure DevOps project nobody uses | app on selected repositories only | T2·03, ADR-002 |
| **Supply chain:** a bad action reaches the island | a mirrored update | carried in, reviewed, signed for | T2·06, ADR-002 |
| **Denial of service:** Entra is down | nobody can sign in | setup user and recovery codes in two safes | ADR-004 |
| **Spoofing:** a leaver's account still works | a developer who moved to a competitor | managed users, provisioning | T2·01 |

## Three bad days (run these against your own design)

| | Question | This design's answer | What fails without it |
|---|---|---|---|
| **1. Entra is down** | who can still get in, and how? | two people, two safes; the island isn't affected | nobody can fix anything |
| **2. An owner is hacked** | what can they change before someone notices? | usually nothing: the role isn't active. If it is, the change is logged and compared | a rule is off, and back on, unseen |
| **3. The old side is hacked** | what can it reach? | the few repositories the app was installed on | everything, if it was installed on "all repositories" |

## AI-specific
- [AI workload] Each agent has its own identity and small reach. It proposes; two people approve rule changes.
- An isolated network can't use a cloud AI service. Decide that openly, so nobody carries code out to get help.

## Left open on purpose
- An active owner can still change a rule by hand (ADR-003).
- Policies on the server and in the cloud can drift apart. Compare them every quarter.
- Pipeline trust boundaries are T2·10's job.
