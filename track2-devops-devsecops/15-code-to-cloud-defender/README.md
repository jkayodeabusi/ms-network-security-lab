# T2·15 · Prioritising Code-to-Cloud Risk with Microsoft Defender for Cloud DevOps Security

**The video:** Track 2 · Block C · AZ-401 (Connect Microsoft Defender for Cloud DevOps Security to other DevOps environments, including Azure DevOps and GitHub).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/15-code-to-cloud-defender/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-where-it-runs.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - **Azure:** a Basic container registry, about **0.17 USD a day**, plus two very small container apps. Tear it down the same day.
> - **Defender CSPM: free for 30 days, then billed by itself**, 0.007 USD per hour for each billable resource. Two running container apps count as one.
>   It stays off until you run `connect.ps1 -EnablePlan`. `teardown.ps1` turns it off.
> - **GitHub:** three small **public** repos in a Free org, free.
> - Steps 1 and 3 to 7 work **without** the paid plan.

> ⚠️ **The three services have holes on purpose, and one of them is on the internet.** The viewers in it are made up. Don't put anything real next to it.

## The story

Quillon Play (fictional) streams films. It has 12,000 open code alerts, and the team works from the top: critical first. The alert that matters is
number 4,850. It's "only" high. But it sits in the search box of the public site, next to the viewers' data.

**Two sizes, and we never mix them:**

| | Where it comes from |
|---|---|
| **3 repos, 3 alerts, 2 running apps** | real: our test organization and subscription, 2026-12-24 |
| **900 repos, 12,000 alerts** | **made up**, by `tools/made-up-catalogue.mjs`. Always the same numbers |

| Repo | The alert | By severity | Where it runs | By where it runs |
|---|---|---|---|---|
| `quillon-recommender` | command line injection, 9.8 | **1** | nowhere, it was never shipped | 3 |
| `quillon-subtitles` | code injection, 9.3 | 2 | inside only | 2 |
| `quillon-watch` | SQL injection, 8.8 | 3 | **on the internet, next to viewer data** | **1** |

## What each piece does

| Piece | Its job | What it stops | The one setting | Plan |
|---|---|---|---|---|
| **Label on the image** | says which repo and commit it was built from | "whose container is this?" | `org.opencontainers.image.source` | free |
| **`tools/rank.mjs`** | puts the alerts in order of where the code runs | fixing code that nobody can reach | exposure first, severity second | free, ours |
| **Defender for Cloud DevOps security** | connects the organization with the cloud | two teams with two lists | which organizations the connector covers | the connector is free |
| **Defender CSPM** | code-to-cloud mapping, attack paths, risk levels | an order without context | the parts you switch on | **paid**, 30 days free |
| **Deployment record** | puts "internet-exposed" on the alert in GitHub | a developer who can't see why it's urgent | `runtime_risks` | worked on our Free org |
| **Copilot Autofix** | writes the draft | an empty page | a test judges it | free, public repos |
| **Microsoft Security DevOps action** | reads the Bicep in a pull request | a storage account that's open to everybody | the tools you list | free |

## Prerequisites

1. A **test GitHub organization** you own (its name must contain `test`), and **GitHub CLI**: `gh auth login --scopes "repo,workflow,admin:org"`
2. A **test Azure subscription** where you're Owner, and **Azure CLI** with Bicep.
3. **Node.js 24** and git. Docker isn't needed: the images are built in GitHub Actions.
4. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>'; SubscriptionId = '<your-test-subscription>' }`

## Run it (in this order)

```powershell
node --test tests/lab.test.mjs           # no sign-in, nothing to install: 11 tests
./scripts/deploy.ps1 -WhatIf             # changes nothing
./scripts/deploy.ps1                     # Step 1: three repos, two running apps, the first scans
./scripts/connect.ps1 -EnablePlan        # Step 2: PAID after 30 days. Asks first. Then the connector by hand, guide G2
./scripts/map.ps1                        # Steps 3 and 4
./scripts/fix.ps1 -Phase Start           # Step 5: the owner, the reason, a draft
./scripts/fix.ps1 -Phase Merge           # after you have read the diff
./scripts/infra-pr.ps1                   # Step 6
./scripts/break-it.ps1 -Phase Open       # Step 7
./scripts/break-it.ps1 -Phase Restore
./scripts/verify.ps1                     # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                   # turns the plan off, deletes the resource group. Permanent, asks first
```

Defender needs time: up to 24 hours for the first results. If you want to see its mapping, **connect first, ship again, and wait before you fix.**

**The 12,000 alerts, without GitHub or Azure:**

```powershell
node tools/made-up-catalogue.mjs alerts  | Out-File alerts.json -Encoding utf8
node tools/made-up-catalogue.mjs running | Out-File running.json -Encoding utf8
'["*"]' | Out-File connected.json -Encoding ascii
node tools/rank.mjs alerts.json running.json connected.json
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | Ship with an address on the image | `repos/quillon-watch/.github/workflows/ship.yml` | [G1](guide/click-through.md#g1) |
| 2 | Connect Defender for Cloud | `scripts/connect.ps1` | [G2](guide/click-through.md#g2) |
| 3 | What runs, and where it came from | `scripts/map.ps1` | [G3](guide/click-through.md#g3) |
| 4 | The same alerts, in two orders | `tools/rank.mjs` | [G4](guide/click-through.md#g4) |
| 5 | To the owner, with the reason | `scripts/fix.ps1` | [G5](guide/click-through.md#g5) |
| 6 | Infrastructure is code too | `repos/quillon-watch/.github/workflows/infra-scan.yml` | [G6](guide/click-through.md#g6) |
| 7 | Break it: one repo isn't connected | `scripts/break-it.ps1` | [break-it.md](break-it.md) |

## What the live run taught us

- **Azure switches on more than you ask for.** We named one part of Defender CSPM. Azure turned on seven of the eight, virtual machine and sensitive data scanning
  included. The script now names every part, on or off.
- **An error doesn't mean that nothing happened.** The same request answered with an error, and the trial had started. Read it back.
- **The app asks for a lot.** Microsoft's GitHub app can read code and write to issues, pull requests and security alerts. We gave it three repos, not all of them.
- **The setup page forgets.** If GitHub's window stays open too long, Azure misses the answer. Guide G2 says what helps.
- **A new repo can look scanned when it isn't.** Default setup, switched on seconds after the first push, had only noticed the workflow files. No alert, because
  the app itself was never scanned. The script now names the languages.
- **Two changes at once are refused.** The push shipped the app while our script was still changing it. Container Apps said no. The script waits now.
- Defender showed the three code findings about three hours after the plan went on (02:03 → 05:11 UTC). All three "High", all three with risk level **Not evaluated**.
- **Defender found the way back to the code.** All four images point to the right repo (Cloud Security Explorer, "Pushed by").
- **And it called the open hole "Low".** No risk factors, no attack path. Two package updates in the images were "Medium", so they came first. The risk levels were still
  empty after 8 hours, and there when we looked again after two and a half days ([output](evidence/live/defender-results.txt)).
- **Why? It didn't see the internet.** We asked Defender which container apps are exposed: no results. `quillon-watch` was public all the time. Microsoft's
  [list of what it checks for exposure](https://learn.microsoft.com/en-us/azure/defender-for-cloud/internet-exposure-analysis) names Kubernetes, not Container Apps. That's our reading; Defender doesn't say why.
- **We allowed three repos, and Defender listed 30.** Findings in the code came only from the three. For the others we saw findings about settings, such as "two reviewers".
  We didn't find out why. So check the inventory, not only the app's permission page.
- **The plan leaves roles behind.** Switching it on added six role assignments to the subscription.

## Known limits (said honestly)

- **Our ranking isn't Defender's.** `rank.mjs` knows three things: does it run, is it on the internet, does it hold viewer data. "Holds viewer data" is a tag that we wrote.
- **Three repos aren't 900.** The 12,000 alerts were ranked for real, but they're made up.
- **The break-it is a list in a file.** We take a repo off *our* list. We didn't disconnect it in Defender.
- **One person played every role.**
- **Defender knew our container apps, but not that one is public**, and it offered no link from the app to its image. With Kubernetes, this can look different. We didn't test that.

## Tested

**Everything ran live: steps 1 to 4, 6 and 7 on 2026-12-24, step 5 and Defender's results on 2026-12-27**, in a test organization and a test subscription ([evidence](evidence/README.md)). Also: 11 of 11 tests, and CodeQL on our own
machine: 3 alerts today, 2 after the fix. `verify.ps1`: 12 PASS, 0 FAIL. Torn down and read back the same day ([output](evidence/live/teardown.txt)).
