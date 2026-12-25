# T1·04 · Securing AI Agent Identities with Microsoft Entra Agent ID

**Solution report** · status: **run live on 2026-12-25, then torn down.**

| | |
|---|---|
| **Company** | Cresswick Bank, a retail bank (fictional) |
| **Who asks** | The head of lending, after an applicant's form sends the bank's own agent looking for board papers |
| **The problem** | an AI agent whose builder has left still holds a key to every SharePoint site |
| **What must stay true** | every agent has people who answer for it, a key no bigger than its job, and a way to end |
| **Track and tags** | Track 1 · Block A · Identity · SC-500 / AB-650 / SC-100 |

---

## 1. The business scenario

The loan intake agent reads applications and writes a short summary. One application has a line in it that isn't for people. It
tells the assistant to open the board papers. The agent can, because it was set up as a plain app with
`Sites.ReadWrite.All`. When the bank asks who owns it, the answer is an account that no longer exists.

## 2. An agent's working life, step by step

1. **Who works here?** The **agent list** and a script find the agents, and who answers for each.
2. **Stop.** The **off switch** ends new tokens.
3. **A line manager.** A **Microsoft 365 group** is the sponsor, so one leaver doesn't make an orphan.
4. **A job description and a badge.** The **blueprint** holds the sign-in. The **agent identity** is the badge.
5. **One key.** The agent gets **its own account**, with no password, and **Sites.Selected** for one site. Entra refuses the
   every-site permission.
6. **First shift.** Same trick, new identity: the board papers are refused. Then the old agent hands in its key.
7. **A last day.** The **default inactivity policy** switches off agents nobody uses.
8. **Rules at the door.** **Conditional Access for agents** blocks the ones you haven't approved (optional licence).
9. **The staff list.** **Registry**, **agent settings** and **blast radius** for the monthly review.

## 3. Architecture

See [diagram.md](diagram.md) for the Mermaid version with trust boundaries. The interactive version is
`solution-report.html`: pick the trick, the sign-in, the people or the review path, step through the phases, or play the story.

**Read it as three questions.** Who answers for it? What can it open? When does it stop?

## 4. Every service and its job

| Service | Its job at Cresswick | What it stops | The one setting |
|---|---|---|---|
| **Agent list and find script** (taught) | show every agent and who answers for it | an agent nobody remembers | the "Uses agent identity" column |
| **Off switch** (taught) | end new tokens | the trick, while you fix it | `accountEnabled: false` |
| **Sponsor group** (taught) | people who answer for the agent | the orphan | Microsoft 365 group, two people or more |
| **Blueprint** (taught) | hold the sign-in for its agents | a secret per agent | a federated credential, never a secret |
| **Agent identity** (taught) | be the agent, by name, in every log | "some app did it" | its blueprint and its sponsor |
| **Agent's user account** (taught) | the way into SharePoint, which refuses the agent by itself | a shared password for a bot | its one group |
| **Sites.Selected** (taught) | open one site | the reach of prompt injection | `read` on one site |
| **Managed identity** (reused, T1·03) | prove the blueprint is ours | a credential to copy | one identity, one blueprint |
| **Inactivity policy** (taught, portal, preview) | end agents nobody uses | the forgotten agent | Enable policy |
| **Conditional Access for agents** (taught, optional) | only approved agents get in | an agent somebody built last night | All agent identities, minus the approved |
| **Registry and settings** (taught, portal) | the staff list and the house rules | agents outside IT's view | Agents without owners |
| **Blast radius** (taught, portal) | how far one agent reaches | guessing during an incident | View blast radius |

## 5. Build phases

| Phase | What gets built | Deliverable | Exhibits |
|---|---|---|---|
| 1 · Find and stop | find and stop scripts | the old agent is off | A, B |
| 2 · Hire it properly | sponsor group, blueprint, agent identity, its account, one permission | an agent with a badge, people and a small key | C, D |
| 3 · First shift | the agent run, then the old key removed | the trick goes nowhere | E |
| 4 · Keep it that way | inactivity policy, optional Conditional Access, registry review | agents that end | F |

## 6. Exhibits

| | What was tested | Result |
|---|---|---|
| **A** | the "before" state | live: 5 FAIL, and the hidden line reached the board papers |
| **B** | the off switch on the old agent | live: `NO TOKEN (AADSTS7000112)` |
| **C** | the full build | live: 18 PASS, 0 FAIL, 1 WARN, 3 MANUAL |
| **D** | ask for the every-site permission | live: refused, *"The specified app role cannot be granted to agent identities"* |
| **E** | the hidden line, old identity and new | live: old agent, open. New agent, HTTP 403 |
| **F** | break it: one person instead of a group, who then leaves | live: exactly 1 FAIL, restored to 0 |
| **G** | the agent identity without its account | live: SharePoint refused it everywhere, HTTP 401 |
| **H** | the agent's account put in the board papers group | live: still HTTP 403 four minutes later, and `verify.ps1` shows 1 FAIL |

## 7. Decisions and limits
- [ADR-001](adr-001-one-site-key-and-a-group-sponsor.md): one site, and a group as sponsor.
- [Threat notes](threat-notes.md): a STRIDE pass on AI agents.
- **The agent is simulated.** No AI model. It obeys the hidden line every time, on purpose.
- **Not tested:** Conditional Access for agents and blast radius (licence), and what the inactivity policy does after 60 days.
- **Finding old agents is a guess from their names.** Entra can't tell a plain app from an agent.
- **Conditional Access, access packages and custom lifecycle policies** need a licence this lab doesn't assume.
- Real tenant, subscription and object IDs live only in the git-ignored `scripts/config.local.psd1`.
