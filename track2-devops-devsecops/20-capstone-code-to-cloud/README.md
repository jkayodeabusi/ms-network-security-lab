# T2·20 · CAPSTONE · Designing a Code-to-Cloud Reference Architecture for Agentic DevOps on Microsoft

**The video:** Track 2 · Block D · capstone · AZ-401 (design objectives from all five areas).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) · [interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/20-capstone-code-to-cloud/architecture/solution-report.html) · [threat notes](architecture/threat-notes.md)

**Decision records:** [001 six small rooms, six keys](architecture/adr-001-six-small-rooms-six-keys.md) ·
[002 every room hands on a proof](architecture/adr-002-every-room-hands-on-a-proof.md) ·
[003 agents ask, people decide](architecture/adr-003-agents-ask-people-decide.md) ·
[004 two answers for every bad day](architecture/adr-004-two-answers-for-every-bad-day.md) ·
[005 the line is a circle](architecture/adr-005-the-line-is-a-circle.md)

> **Nothing to deploy, nothing to pay for.** This is a design episode. It puts together what T2·01 to T2·19 built.

## The brief

Penhallow Ferries (fictional). 60 repos on GitHub, some pipelines in Azure DevOps, everything runs on Azure. Two AI agents joined this year: one writes code, one sorts reports.
A third one, for incidents, starts next month. The board of directors has one wish: *"Show us the whole thing on one page. And show us where a person says yes."*

| # | Requirement | Where it's answered |
|---|---|---|
| R1 | If one identity is stolen, only one part of the line is lost | ADR-001 |
| R2 | From a running container we can find the commit, the reviewer and the build | ADR-002 |
| R3 | Agents may work at night, and can't change production at night | ADR-003 |
| R4 | One broken control isn't a disaster | ADR-004 |
| R5 | What happens in production becomes work, not an email | ADR-005 |

## Three designs

| | A. One big gate before production | B. Every tool, switched on | **C. A chain of small rooms (chosen)** |
|---|---|---|---|
| Meets R1 · R2 · R3 · R4 · R5 | ✗ · ✓ · ✗ · ✗ · ✗ | ✗ · ✗ · ✗ · ✗ · ✓ | ✓ · ✓ · ✓ · ✓ · ✓ |
| Controls in the model | 6 | 10 | 19 |
| Bad days nothing answers (of 13) | **6** | **4** | 0 |
| … if the worst control fails too | 7 | 5 | 0 |
| Choose it when | one small app, one team | the first quarter, to see what you have | **more than one team, or any AI agent that can write** |

The last rows come from [design/check-design.mjs](design/check-design.mjs), a **model**. It reads our own lists and counts. "Answered" means that a control exists for that day.
It doesn't mean that the control never fails. We chose the 13 days ourselves: one from each hands-on episode it could learn from.

```powershell
node design/check-design.mjs
```

## Use it on your own platform

1. Fill in [design/reference.json](design/reference.json): for each stage, who works there, what they may do, what an agent may do, and what it hands on.
2. `node design/check-design.mjs`. Six rules look at your answers. (Remove the `assert` lines for our own numbers first.)
3. Strike out the controls you don't have in [design/bad-days.json](design/bad-days.json). What's left without an answer is your plan for next quarter.
4. Copy the ADRs. Keep the part called **What would change our mind**.

## The six stages, in both products

| Stage | GitHub | Azure DevOps |
|---|---|---|
| Plan | issues, safe outputs (T2·18) | Azure Boards, work item links |
| Code | rulesets, code owners, merge queue (T2·02) | branch policies, required reviewers |
| Build | reusable workflows, attestations (T2·05, T2·09) | templates with `extends`, required by a check |
| Release | environments, OIDC (T2·07, T2·08) | environments, approvals and checks, workload identity federation |
| Run | – | Azure: Defender for Cloud (T2·15), Application Insights (T2·19) |
| Respond | an issue, then a pull request | a work item, then a pull request |

## Where it plugs into Track 1

| Neighbour | What it adds | Episode |
|---|---|---|
| Microsoft Entra Agent ID | an identity, an owner and an end date for each agent | T1·04 |
| Microsoft Purview DLP | what may leave a laptop, also through a coding agent that runs there | T1·18 |
| Defender for Cloud | the same findings, seen from the cloud side | T1·24 |
| Defender XDR and Sentinel | an attack, not only a slow page | T1·26 |

## Case study (AZ-401 style)

A company has 60 repos. Requirements: no long-lived secrets; two teams share one deployment pipeline; a deployment to production needs a person from operations; each image must be traced to its source;
the coding agent may open pull requests.

<details><summary>1. A pipeline signs in to Azure with a client secret that ends next month. What do you change, with the least work later?</summary>

**Workload identity federation (OIDC)**, limited to the production environment. A longer secret, or a secret in Key Vault, is still a secret that somebody has to change.
</details>

<details><summary>2. Every repo must run the same security steps, and a team must not be able to remove them. What do you use?</summary>

**One central template.** In Azure Pipelines: a template with `extends`, and a required template check on the environment. In GitHub: a reusable workflow, and a ruleset that requires it. Copied YAML can be changed in every repo.
</details>

<details><summary>3. The coding agent opened a pull request, and its owner wants to approve it. The rule needs one approval. Is that enough?</summary>

**No.** The person who asked the agent for the work isn't an independent reviewer. A second person approves, and the ruleset says so (T2·17).
</details>

<details><summary>4. You want AI to investigate incidents, and you must limit the damage it can do. Which two settings come first?</summary>

**What it can reach** (its role: read only, on one resource group) and **how it acts** (review mode, so a person approves). The prompt comes later. A prompt is a wish. A role is a wall.
</details>

<details><summary>5. Management wants to know how fast you recover. Which number, and where from?</summary>

**Time to restore:** from the moment the bad release went live to the moment the fix did. It comes from the deployment records, not from the alert's timestamps alone.
</details>

## Status

Design and documents checked on 2026-12-25 (UTC). Nothing here is deployed. T2·01 to T2·19 build the pieces, and each of them says in its README what was run live and what wasn't.
