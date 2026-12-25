# ADR-001: The agent gets a key to one site, and a group answers for it

**Status:** accepted · **Episode:** T1·04 · **Date:** 2026-12-25

## Context
The loan intake agent reads text written by strangers. Prompt injection can't be filtered out completely, so the design has to
hold when the model is fooled. The agent's builder has left, and nobody noticed.

## Decision 1: what limits the damage?
| | A. Better prompt and content filter | B. Keep the old app, watch it closely | C. Agent identity with Sites.Selected (chosen) |
|---|---|---|---|
| Holds when the model is fooled | no | no, you see it afterwards | yes |
| Entra knows it's an agent | no | no | yes: sponsor, agent logs, agent policies |
| Can be given every site by mistake | yes | yes | Microsoft lists those permissions as blocked for agents |
| Work | low | medium, for ever | one grant per site |

**C.** Filters are still worth having (T1·15). They're the second line, not the first.

## Decision 2: who is the sponsor?
| | One person | Security group | Microsoft 365 group (chosen) | Dynamic group |
|---|---|---|---|---|
| Survives one person leaving | no | — | yes | yes |
| Entra accepts it as a sponsor | yes | not with assigned members | yes | yes |
| Extra licence | no | no | no | Entra ID P1 |

**A Microsoft 365 group with at least two people.** `verify.ps1` counts people who still have an active account.

## Decision 3: how does the agent reach SharePoint?
| | The agent identity by itself | An agent's user account (chosen) | Go back to a plain app |
|---|---|---|---|
| Worked on our live run | no, HTTP 401 every time | yes | yes, and that's how we got here |
| Password to steal | none | none | none, if it uses a managed identity |
| What limits it | — | the group it's in, **and** Sites.Selected on one site | whatever someone grants |
| Entra knows it's an agent | yes | yes, the sign-in log names both | no |

**An agent's user account.** The cost: it's a user, so company-wide teams and "all users" rules take it in. Check its groups.

## Consequences
- A second site means a second grant. That's a decision someone makes, not a side effect.
- A group can empty out over time too. The check counts people, so it notices.
- The blueprint becomes the thing to protect. Anyone who can use its managed identity can be the agent.
