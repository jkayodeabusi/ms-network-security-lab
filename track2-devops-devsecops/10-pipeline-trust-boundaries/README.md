# T2·10 · Designing Pipeline Trust Boundaries for GitHub Actions and Azure Pipelines

**The video:** Track 2 · Block B · architecture checkpoint · AZ-401 (pipelines, agents, security), GH-200 (runners, securing workflows).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/10-pipeline-trust-boundaries/architecture/solution-report.html) ·
[threat notes](architecture/threat-notes.md)

**Decision records:** [001 reviewed or not](architecture/adr-001-reviewed-or-not.md) ·
[002 build and deploy are strangers](architecture/adr-002-build-and-deploy-are-strangers.md) ·
[003 tiers by who gets hurt](architecture/adr-003-tiers-by-who-gets-hurt.md) ·
[004 a clean machine for every job](architecture/adr-004-a-clean-machine-for-every-job.md) ·
[005 production asks too](architecture/adr-005-production-asks-too.md)

> **Nothing to deploy, nothing to pay for.** This is a design episode. It uses what T2·05 to T2·09 built.

## The brief

Northgate Rail (fictional). 180 repos on GitHub, 60 older pipelines in Azure DevOps. A student's pull request on the station-poster site
printed everything its pipeline could sign in to, and the station gates were on the list.

| # | Requirement | Where it's answered |
|---|---|---|
| R1 | A stranger's pull request reaches nothing worth stealing | ADR-001 |
| R2 | A stolen build can't deploy; a stolen deploy can't change the build | ADR-002 |
| R3 | Some jobs reach a private network | ADR-004 |
| R4 | Small changes stay fast | ADR-003 |
| R5 | The bill doesn't explode | ADR-004 |

## Three designs

| | A. One box | B. Everything locked | **C. Tiers (chosen)** |
|---|---|---|---|
| Machines | one shared pool, always on | everything on the private network | clean hosted machines; private ones only for tier 1 |
| Identities | one | one per app | one per app and tier |
| Approvals | none | every deploy | tier 1 only |
| Meets R1 · R2 · R3 · R4 · R5 | ✗ · ✗ · ✓ · ✓ · ✓ | ✓ · ✓ · ✓ · **✗ · ✗** | ✓ · ✓ · ✓ · ✓ · ✓ |
| From a pull request, a thief reaches | **everything** | nothing | nothing |
| Example month: runners | $832 | $1,665 | $633 |
| Example month: approvals | 0 | 1,184 (493 hours of waiting) | 24 (10 hours) |
| Choose it when | never | every app you have is tier 1 | **most companies** |

The last rows come from [design/check-design.mjs](design/check-design.mjs): a **model**, with made-up numbers for the month and GitHub's
list prices of 2026-12-24, before included minutes. Design A is priced on standard hosted machines, to compare like with like.

```powershell
node design/check-design.mjs
```

## Use it on your own platform

1. Take your most boring repo. Write down everything its pipeline can sign in to.
2. Put your arrows and your numbers in [design/boundaries.json](design/boundaries.json), then run the script. (It also checks this lab's own
   expected answers. Remove the `assert` lines when the numbers are yours.)
3. Give every app a tier by asking who gets hurt, not who shouts loudest.
4. Copy the ADRs. Keep the part called **What would change our mind**.
5. Run the three bad days in [threat-notes.md](architecture/threat-notes.md) against your drawing.

## The same five lines in both products

| Line | GitHub Actions | Azure Pipelines |
|---|---|---|
| 1 Reviewed or not | fork approval, read-only token, no secrets on pull requests (T2·06) | no secrets to fork builds; job scope limited to the project |
| 2 Build or deploy | separate jobs; `id-token` only where it's needed | separate stages; the service connection only in the deploy stage |
| 3 Which tier | environments, each with its own federated credential (T2·07) | environments with checks; one service connection per app; required template |
| 4 Which machine | hosted runners; runner groups; Azure private networking | Microsoft-hosted agents; Managed DevOps Pools; a pool per project |
| 5 The last door | attestation checked before the deploy, or by the cluster (T2·09) | the same check: `gh attestation verify` in the deploy stage |

## Design questions (AZ-401 and GH-200 style)

<details><summary>1. A pipeline must deploy to a private virtual network, with no servers to maintain and a clean agent per job. What do you choose?</summary>

**Managed DevOps Pools**, connected to your virtual network. Self-hosted agents reach it too, but you maintain them.
</details>

<details><summary>2. A new pipeline must not use the production service connection until its owner decides. What do you change?</summary>

**Pipeline permissions** on the service connection: turn off open access and allow pipelines one by one.
</details>

<details><summary>3. Two teams share a self-hosted pool to save money. What is the risk, and the smallest fix?</summary>

One team's job can leave something behind for the next one. **Separate pools per project**, or agents that run one job and are rebuilt.
</details>

## Status

Design and documents checked on 2026-12-24. Facts were checked against GitHub's docs and Microsoft Learn on the same day.
Nothing here is deployed: T2·05 to T2·09 build the pieces.
