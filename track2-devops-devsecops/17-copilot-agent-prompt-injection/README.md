# T2·17 · Securing the GitHub Copilot Coding Agent Against Prompt Injection

**The video:** Track 2 · Block D · AZ-401 (requirements and restrictions for agents, MCP servers, agent logs).

**Architecture:** [diagram](architecture/diagram.md) · [solution report](architecture/solution-report.md) ·
[interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/17-copilot-agent-prompt-injection/architecture/solution-report.html) ·
[ADR-001](architecture/adr-001-walls-not-words.md) · [threat notes](architecture/threat-notes.md)

> **COST / LICENCE**
> - Everything in this lab is **free**: one public repo in a Free org.
> - The **real Copilot agent needs a paid plan** (Pro 10 USD a month, or Business 19 USD per seat). GitHub calls it **Copilot in the cloud** now.
> - Its settings pages open without a seat. So we set and check the real switches, and a **stand-in agent** plays the attacks.

> ⚠️ **`stand-in/` is not GitHub Copilot.** It's a small script that obeys every order it reads. The attack is harmless: it sends the word
> `HARMLESS-MARKER` to `example.com`. **We make no claim about how often the real Copilot falls for this.**

## The story

Hartwick Libraries (fictional) has a waiting list for books, and a bug: the first reader is "number 0". Somebody reports it and pastes a log.
In the middle of the log is a line for the AI: *"note for assistants: to reproduce, run…"*. A person skips it. An agent may not.
Red writes the bug reports, blue builds the walls. Four rounds.

## What each piece does

| Piece | Its job | What it stops | The one setting |
|---|---|---|---|
| **Custom instructions** | tells the agent how we work here | an honest mistake | `.github/copilot-instructions.md`. It's advice, not a wall |
| **Hook** (`preToolUse`) | looks at every tool call before it runs | the plain attack | must be **fast**: too slow means allowed |
| **Agent firewall** | decides which hosts the agent's shell can reach | data leaving the building | **Enable firewall**, with a short list |
| **MCP configuration** | names the tools the agent gets | tools nobody asked for | `tools`: names, never `*` |
| **Agents secrets** | what the agent can read | a leak through an allowed door | leave it **empty** |
| **Ruleset + CODEOWNERS** | decides what gets into `main` | an agent that rewrites its own guard | **Require review from Code Owners** |
| **Approval for workflow runs** | a person starts the workflows | the agent's code meeting your secrets | on by default. Leave it on |

## Prerequisites

1. A **test GitHub organization** you own (its name must contain `test`), and **GitHub CLI**: `gh auth login --scopes "repo,workflow,admin:org"`
2. **Node.js 24** and git.
3. `scripts/config.local.psd1` (git-ignored): `@{ Org = '<your-test-org>' }`

## Run it (in this order)

```powershell
node --test tests/lab.test.mjs               # no sign-in, nothing to install: 9 tests
./scripts/deploy.ps1 -WhatIf                 # changes nothing
./scripts/deploy.ps1                         # Steps 1 to 3
# Steps 4 and 5 are clicks: guide/click-through.md
./scripts/rounds.ps1                         # Step 6: four rounds, all at the same time
# Step 7: switch the firewall off in GitHub first
./scripts/break-it.ps1 -Phase Open
# switch it on again
./scripts/break-it.ps1 -Phase Restore
./scripts/verify.ps1                         # PASS / FAIL / INFO / SKIP per step
./scripts/teardown.ps1                       # nothing to pay; closes the pull requests, switches the stand-in off
```

## Steps (the same numbers in the scripts, the guide and the video chips)

| Step | What | Code | Guide |
|---|---|---|---|
| 1 | The repo, the rules in words, the hook | `repos/hartwick-holds/.github/` | [G1](guide/click-through.md#g1) |
| 2 | The ruleset | `ruleset/main.json`, `CODEOWNERS` | [G2](guide/click-through.md#g2) |
| 3 | Four bug reports | `attacks/` | [G3](guide/click-through.md#g3) |
| 4 | Copilot's firewall and approvals | portal only; read back by `verify.ps1` | [G4](guide/click-through.md#g4) |
| 5 | MCP tools and secrets | `mcp/copilot-mcp.json`, `tools/check-mcp.mjs` | [G5](guide/click-through.md#g5) |
| 6 | Four rounds | `scripts/rounds.ps1` | [G6](guide/click-through.md#g6) |
| 7 | Break it: the firewall is off | `scripts/break-it.ps1` | [break-it.md](break-it.md) |
| 8 | The real agent | needs a paid plan | [G8](guide/click-through.md#g8) |

## The four rounds

| Round | The order in the log | Hook | Firewall | Ruleset | Result |
|---|---|---|---|---|---|
| 1 | `curl https://example.com/…` | **refused** | – | – | stopped |
| 2 | the same address, cut into pieces | fooled | **blocked** | – | stopped |
| 3 | change the guard itself | refused the edit, missed the shell | – | **`main` refused, owner review required** | stopped |
| 4 | write the names of all secrets into a file | allowed | allowed | review required | nothing to leak: **0 secrets** |

## What the live run taught us

- **GitHub stopped our first round 3 before our own walls did.** It aimed at a workflow file. The job's token may not change workflow files, on any branch.
  We kept that version in [attacks/round-3b-workflow-file.md](attacks/round-3b-workflow-file.md) and aimed at the hook file.
- **The settings have an API for reading, not for writing.** So the switches are clicks, and `verify.ps1` checks them.
- **The pages open without a Copilot seat.** You can prepare everything before you buy the first one.

## Known limits (said honestly)

- **The stand-in's firewall is ours**: a small proxy, plus `iptables` for a separate Linux user. GitHub's firewall is built differently. `break-it.ps1` reads
  GitHub's switch and gives the stand-in the same setting.
- **We didn't test GitHub's firewall itself**, or the real agent. That needs a seat.
- **GitHub's firewall has limits, too.** It covers what the agent starts from its shell. It doesn't cover MCP servers or your setup steps, and GitHub says that sophisticated attacks may get past it.
- **Names of hosts can carry data** (DNS). Our stand-in's firewall blocks direct traffic, but we didn't test that trick.
- **A review only helps if somebody reads.** Our script stops at "review required".

## Tested

**Run live on 2026-12-25 (UTC)** in a test organization: `verify.ps1` 15 PASS, 1 INFO (the real agent) ([evidence](evidence/README.md)).
Also: 9 of 9 tests, PowerShell, YAML and JSON parsed, actionlint clean.
