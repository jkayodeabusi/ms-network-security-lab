# T2·04 · Designing a Secure DevOps Platform on GitHub Enterprise and Azure DevOps

**The video:** Track 2 · Block A · architecture checkpoint · AZ-401 (source control, authentication, security and compliance), GH-100 (deployment options).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/04-secure-devops-platform-design/architecture/solution-report.html) ·
[threat notes](architecture/threat-notes.md)

**Decision records:** [001 one home and one island](architecture/adr-001-one-home-one-island.md) ·
[002 organizations follow rules, not teams](architecture/adr-002-organizations-follow-rules.md) ·
[003 rulesets change by pull request](architecture/adr-003-rulesets-by-pull-request.md) ·
[004 owner on request, key behind glass](architecture/adr-004-owner-on-request-break-glass.md) ·
[005 evidence the owners can't touch](architecture/adr-005-evidence-out-of-reach.md)

> **Nothing to deploy, nothing to pay for.** This is a design episode. It uses what T2·01, T2·02 and T2·03 built.

## The brief

Larkfield Bank (fictional). An auditor asks: *who can change the rules, who did, and how would you know?*

| # | Requirement | Where it's answered |
|---|---|---|
| R1 | 600 developers move to GitHub | ADR-001, ADR-002 |
| R2 | Ten years of Azure Boards and release pipelines stay in use for now | ADR-001 |
| R3 | A team of 18 works on a network with no internet connection | ADR-001 |
| R4 | One stolen admin session must not be able to change the rules quietly | ADR-003, ADR-004 |
| R5 | Evidence for an audit in 90 days, that admins can't delete | ADR-005 |

## Three designs

| | A. All in the cloud | **B. One home, one island (chosen)** | C. All self-hosted |
|---|---|---|---|
| GitHub Enterprise Cloud with managed users | yes | yes | no |
| Azure DevOps | switched off | boards and releases stay; retired as they empty | switched off |
| GitHub Enterprise Server | no | small, for the isolated team | for everyone |
| Meets R1 · R2 · R3 · R4 · R5 | ✓ · ✗ · **✗** · ✓ · ✓ | ✓ · ✓ · ✓ · ✓ · ✓ | ✓ · ✗ · ✓ · ✓ · ✓ |
| You patch and upgrade it | nothing | one small server | everything |
| What you give up | the isolated team, and time for the migration | one set of policies: three places to secure | cloud features, and your weekends |
| Choose it when | nobody is isolated and the old pipelines are gone | **today, at this bank** | no code may be in any cloud |

**Data residency isn't a fourth design.** It changes *where* Design A or B's cloud part is stored. It is still a cloud, so it can't meet R3.

## Use it on your own platform

1. Copy the requirements table and replace the rows with yours.
2. Cross out every design that fails one row. Compare only what's left.
3. For each decision, write what you gave up and **what would make you change your mind**. The ADRs here have both.
4. Run the three bad days in [threat-notes.md](architecture/threat-notes.md) against your drawing.

## Design questions (AZ-401 and GH-100 style)

<details><summary>1. A team must host code on a network with no internet connection. Data residency or Enterprise Server?</summary>

**Enterprise Server**, with self-hosted runners. Data residency is still a cloud service.
</details>

<details><summary>2. An engineer must manage an organization's rulesets with least privilege. What do you assign?</summary>

**A custom organization role** with "Manage organization ref update rules and rulesets". Organization owner works too, and gives far too much.
</details>

<details><summary>3. Management keeps Azure Boards but moves the code to GitHub. How do you connect them?</summary>

**The Azure Boards app**, installed on selected repositories. It signs in as the app. A personal token would tie the link to one person.
</details>

## Status

Design and documents checked on 2026-12-24. Facts were checked against GitHub's docs and Microsoft Learn on the same day.
Nothing here is deployed: the pieces that can be tested are tested in T2·01, T2·02 and T2·03.
