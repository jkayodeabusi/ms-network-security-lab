# T2·16 · Designing a DevSecOps Scanning Strategy: Prevention-First or Gate-Based

**The video:** Track 2 · Block C · architecture checkpoint · GH-500 (secure SDLC), AZ-401 (scanning strategy), shared with SC-100.

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/16-devsecops-scanning-strategy/architecture/solution-report.html) ·
[threat notes](architecture/threat-notes.md)

**Decision records:** [001 the earliest place that can know](architecture/adr-001-the-earliest-place-that-can-know.md) ·
[002 four questions](architecture/adr-002-four-questions-before-we-stop-somebody.md) ·
[003 old findings never block new work](architecture/adr-003-old-findings-never-block-new-work.md) ·
[004 an exception is a promise with a date](architecture/adr-004-an-exception-is-a-promise-with-a-date.md) ·
[005 the emergency lane](architecture/adr-005-the-emergency-lane-is-shorter-not-open.md)

> **Nothing to deploy, nothing to pay for.** This is a design episode. It uses what T2·11 to T2·15 built.

## The brief

Tarnbeck Water (fictional). 1,400 repos. In one week, two things went wrong. An urgent fix for the leak alarm waited nine hours, because a gate
found a medium problem in a test file nobody had touched. And a storage key went out in another repo, where the scanner "only reported".
One team had too much gate. The other had none.

| # | Requirement | Where it's answered |
|---|---|---|
| R1 | New serious problems don't reach the main branch | ADR-001, ADR-002 |
| R2 | People are stopped rarely, and for a good reason | ADR-002, ADR-003 |
| R3 | Old problems get fixed too | ADR-003 |
| R4 | Every "not now" has an owner and an end | ADR-004 |
| R5 | An urgent fix can go out tonight | ADR-005 |

## Three strategies

| | A. Gate on everything | B. Report everything | **C. Prevent, then a small gate (chosen)** |
|---|---|---|---|
| Meets R1 · R2 · R3 · R4 · R5 | ✓ · **✗** · ✗ · ✗ · **✗** | **✗** · ✓ · ✗ · ✗ · ✓ | ✓ · ✓ · ✓ · ✓ · ✓ |
| Example month: somebody is stopped | 3,450 times | 0 | 290 |
| … and it was worth it | 6 in 100 | — | 77 in 100 |
| Serious ones that go through | 0 | **224** | 0 |
| Hours of work | 3,450 | 1,344 | 290 |
| Choose it when | a very small, very critical repo | the first weeks of a rollout | **most companies** |

The last rows come from [design/check-design.mjs](design/check-design.mjs): a **model** with a made-up month. It counts a finding as "worth stopping"
only when it's new, serious and real. It also pretends the scanners see everything. **They don't.** "0 go through" means 0 of the ones a scanner found.

```powershell
node design/check-design.mjs
```

## Use it at your own company

1. Take last month's findings from one busy repo. Count how often somebody was stopped, and how often it was worth it.
2. Put your numbers and your rules in [design/strategy.json](design/strategy.json), then run the script. (It also checks this lab's own expected
   answers. Remove the `assert` lines when the numbers are yours.)
3. Put your exceptions in a file like [design/exceptions.example.json](design/exceptions.example.json). The script tells you which ones aren't valid.
4. Copy the ADRs. Keep the part called **What would change our mind**.

## The same rules in both products

| Rule | GitHub | Azure Repos and Azure Pipelines |
|---|---|---|
| Stop a key at the push | push protection, delegated bypass (T2·11) | push protection in GitHub Advanced Security for Azure DevOps |
| Stop **new** serious problems in code | code scanning rule in a ruleset (T2·12) | the status check `AdvancedSecurity/NewHighAndCritical`, with a build validation policy |
| Stop **new** bad packages | dependency review, `fail-on-severity: high` (T2·13) | the same status check: it reads code, packages and secrets |
| Make everybody fix the **old** ones first (not our choice) | — | `AdvancedSecurity/AllHighAndCritical` |
| Report with a date | security campaigns (T2·14) | alerts, and work items in Azure Boards |
| Try a rule without stopping anybody | ruleset in evaluate mode (GitHub Enterprise) | an optional branch policy |

## Design questions (GH-500 and AZ-401 style)

<details><summary>1. You add a code scanning rule to a ruleset for 1,400 repos. In 60 of them, every pull request is now stopped, with no findings. Why?</summary>

Code scanning **isn't set up** in those 60 repos. The rule also stops a pull request when the required tool isn't configured, or hasn't finished. Turn on the scanner first.
</details>

<details><summary>2. You want to stop pull requests that add a package with a known serious problem, but not the ones that only touch old packages. What do you use?</summary>

**Dependency review** as a required check. It looks at the difference between the two branches. Dependabot alerts look at everything the repo already has.
</details>

<details><summary>3. In Azure Repos, a repo has 300 old high findings. You want to stop new ones today without stopping all work. Which status check?</summary>

**`AdvancedSecurity/NewHighAndCritical`**, with a build validation policy that scans the pull request's branch. `AllHighAndCritical` stops every pull request until all 300 are gone.
</details>

<details><summary>4. A manager wants to know if the gate helps or only annoys people. Which number do you show?</summary>

**How many stops were worth it.** The number of findings only says that the scanner is busy.
</details>

## Status

Design and documents checked on 2026-12-24. Facts were checked against GitHub's docs and Microsoft Learn on the same day.
Nothing here is deployed: T2·11 to T2·15 build the pieces.
