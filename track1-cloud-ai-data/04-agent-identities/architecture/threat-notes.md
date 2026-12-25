# T1·04: threat notes

A short STRIDE pass on AI agents that sign in.

| Threat | Example at Cresswick | Control in this lab | Left for later |
|---|---|---|---|
| **Spoofing:** a stolen agent credential | a client secret copied from a build script | no secret: the blueprint trusts one managed identity | Conditional Access for agents (Step 8) |
| **Tampering:** the agent changes files | a hidden line asks it to edit an application | read only on one site | — |
| **Repudiation** | "the system did it" | a separate identity per agent; the audit log marks agents | alerts in Sentinel (T1·27) |
| **Information disclosure:** prompt injection | a hidden line sends the agent to the board papers | Sites.Selected: the other site is refused | Prompt Shields (T1·15) |
| **Denial of service:** the wrong agent switched off | a sponsor presses Disable on the live agent | only an owner or an admin can switch it back on, so have both | — |
| **Elevation of privilege:** a bigger key | someone "just" adds Sites.ReadWrite.All | Entra refused it on our live run; `verify.ps1` checks for exactly one permission | — |
| **Elevation of privilege:** the wrong group | the agent's account joins a company-wide team by itself | Sites.Selected is the second lock; `verify.ps1` prints a WARN | leave agent accounts out of "everyone" groups |
| **Nobody at home:** the orphan | the builder leaves, the agent carries on | group sponsor, checked by people who still work here; inactivity policy | sponsor tasks in lifecycle workflows (extra licence) |

## AI-specific
- **[AI attack] Untrusted text is an input, not an instruction.** The model can't always tell the difference. The identity can.
- **[AI workload] An agent doesn't get tired or suspicious.** It will follow the same bad line a thousand times. Small keys matter more, not less.
- **The inactivity policy looks at use.** A busy orphan is invisible to it.
- **Names are the only clue for old agents.** A plain app called "Project Falcon" won't show in `find-agents.ps1`. Ask the teams.
- **An agent with an API key never asks Entra.** None of this covers it. Find those in the registry and in your code.
