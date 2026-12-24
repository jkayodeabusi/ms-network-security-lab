# T2·02: threat notes

| Threat | Example at Tillbridge | Control in this lab | Left for later |
|---|---|---|---|
| **Tampering:** history rewritten | Friday's `--force` removes the fix | block force pushes; empty bypass list | — |
| **Tampering:** a release moves | `v1.0.0` pointed at other code | tag ruleset on `v*` | signed artifacts (T2·13) |
| **Elevation:** the guard edits the guard | a PR removes its own reviewer from CODEOWNERS | `/.github/` owned by the payments team; file read from the base branch | — |
| **Spoofing:** a fake green check | a token reports `test: success` | check pinned to GitHub Actions | hardened workflows (T2·06) |
| **Repudiation:** a quiet bypass | an admin "just this once" | rule suites; `bypass-audit.ps1` weekly | SIEM alert (T1·25) |
| **Integrity:** two green PRs, red main | a rename and a new caller | merge queue | — |
| **Information disclosure:** secret in history | `.env` committed, then deleted | rotate first; push rules (paid) | push protection (T2·11) |

## AI-specific
- The agent's limits (own branch, no approval, no merge) are GitHub's. "A human approves" exists only if the ruleset requires it.
- The person who asked the agent for a change can't be its approver, so plan a second reviewer for agent work.
- An agent that can edit `.github/` can edit its own checks. CODEOWNERS sends that to the payments owners.
