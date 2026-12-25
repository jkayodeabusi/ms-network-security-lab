# T2·20: threat notes

## Three bad days for the whole line

| | What happens | What the design does | What's still open |
|---|---|---|---|
| **1. A stolen laptop, Friday night** | somebody is signed in as a developer | they can push a branch. A second person must approve, and no key for Azure is on that laptop | they read all the code this person could read. End the session, look at what was cloned |
| **2. One line in a bug report** | the text tells our agents what to do, and three agents read it, one after the other | the first can only ask. The second only has its own branch. The third only proposes. The people are at three doors | a person who trusts a nice text. Show who wrote it, and what was refused |
| **3. The build itself is bad** | somebody changes the shared workflow. Every image is signed, and every image is wrong | the shared workflow has its own repo, code owners and pinned actions (T2·05, T2·06). Traces and Defender look at what runs | the signature says **who built it**, not that it's good. This is the room to guard best |

## STRIDE

| Threat | Example at Penhallow | Record |
|---|---|---|
| Spoofing | an image that says "I'm version 12" | 002 |
| Tampering | a change to the shared build | 001, 004 |
| Repudiation | "the agent did it": who sent the agent? | 002, 003 |
| Information disclosure | customer text in a trace | 005 |
| Denial of service | an agent that restarts things all night | 003 |
| Elevation of privilege | a build that may also deploy | 001 |

## AI-specific
- **[AI workload]** Agents hand text to each other. A lie travels with it. So every room checks proofs, not stories.
- **[AI attack]** Attackers use agents too, and those don't sleep. Speed is one more reason for short-lived tokens.
- **[AI defender]** Agents read a thousand traces while we find our glasses. Use that. The yes stays with a person.
- Every agent has an owner, an end date, and a switch that turns it off. Try the switch.
