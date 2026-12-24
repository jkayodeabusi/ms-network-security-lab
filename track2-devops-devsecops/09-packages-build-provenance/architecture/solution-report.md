# T2·09 · Securing Packages and Build Provenance with Azure Artifacts and GitHub Attestations

**Solution report** · status: **built and run live 2026-12-24** · output in [`../evidence/`](../evidence/)

| | |
|---|---|
| **Company** | Orrin Medical (fictional) |
| **The problem** | an inspection in ten days, and a build log that can't say what's in a release or who built it |
| **What must stay true** | every package approved by a person; every deployed file made by one trusted build; the proof still there in a year |
| **Track and tags** | Track 2 · Block B · GH-200, AZ-401 |

## 1. The design
1. **One door in.** A feed with one upstream. A person promotes exact versions to the `@Release` view.
2. **The build is a Feed Reader.** It uses the list and can't add to it. No password, no Azure role.
3. **One trusted build.** A reusable workflow in its own repo. The job that signs runs nothing from a package.
4. **The proof lives with the file** in an immutable release.
5. **No proof, no deploy.** The check asks for the repo **and** the signer workflow.

## 2. Build phases
| Phase | What gets built | Deliverable |
|---|---|---|
| 1 · The way in | feed, view, approval script | an approved list |
| 2 · The identity | managed identity, Feed Reader | a build that can't let strangers in |
| 3 · The way out | `trusted-build.yml`, immutable releases | a signed, locked release |
| 4 · The check | `verify-build` | deploys only what's proven |
| 5 · Break it | `break-it.ps1` | one line walks around all of it |

## 3. Exhibits
| | Exhibit | Result |
|---|---|---|
| A | Bicep, PowerShell, YAML, JSON; actionlint | PASS (2026-12-24; `evidence/offline-checks.txt`) |
| B | real npm against an approved list and an open registry, on one machine | 9 of 9 (`evidence/npm-behaviour.txt`) |
| C | the questions asked about two real packages | `semver` passes, `left-pad` is refused: deprecated (`evidence/approval-questions.txt`) |
| D | a proven release deployed; one byte changed | deployed; refused (`evidence/live/moves.txt`) |
| E | the side door | passes the repo check, fails the signer check (`evidence/live/moves.txt`) |
| F | the suggested package, before and after the one line | refused, 404; installed; refused again (`evidence/live/suggestion-and-break-it.txt`) |
| G | the whole feed, without the approved list | a Reader is refused too (same file) |

## 4. Decisions and limits
- [ADR-001](adr-001-reader-view-trusted-build.md): builds read an approved list, and only one workflow may sign.
- The deploy target is a stand-in. The "attacker's" package is a harmless public one.
- Signed statements from public repos are public for good.
