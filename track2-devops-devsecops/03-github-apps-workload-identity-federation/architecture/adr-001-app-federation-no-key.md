# ADR-001: A small GitHub App with a federation policy, and no private key

**Status:** accepted, preview feature · **Episode:** T2·03 · **Date:** 2026-12-24

## Context
A nightly workflow must read one other repository. Today it uses a classic PAT that can read everything its author can.

## Options
| | A. Classic PAT | B. Fine-grained PAT | C. App + private key in a secret | D. App + workload federation (chosen) |
|---|---|---|---|---|
| Reach if it leaks | everything the person can read | chosen repos | everything the app has, until someone removes the key | one repo, up to one hour |
| Stored secret | yes | yes | yes, and it never expires | **none** |
| Survives the author leaving | no | no | yes | yes |
| Can be copied and used elsewhere | yes | yes | yes | no: repo, file, branch and event must match |
| Status | GA | GA | GA | **public preview** |

## Decision
**D** for workflows on GitHub. Where a preview isn't allowed, or the robot runs outside GitHub Actions, use **C** with the key in
Key Vault (T1·03), never in a repo secret.

## Consequences
- The trusted workflow file and branch become as sensitive as a key: ruleset and CODEOWNERS on them (T2·02).
- A policy trusts one file, so ten workflows need ten policies, and ten is the limit per app. That pushes us to small apps, which we want.
- The policy can't lower permissions (facts F5): the app's own permissions are the ceiling.
- The app can't be made public or transferred while it has policies.
